part of 'study_room_screen.dart';

extension _StudyRoomActions on StudyRoomState {
  void _syncPolling() {
    _pollTimer?.cancel();
    if (_activeRoom != null && _activeRoom!['status'] != 'finished') {
      _pollTimer = Timer.periodic(const Duration(seconds: 6), (_) {
        if (_polling ||
            (_pollFailures > 0 &&
                _pollTimer!.tick % (1 << _pollFailures) != 0) ||
            WidgetsBinding.instance.lifecycleState ==
                AppLifecycleState.paused) {
          return;
        }
        _pollActiveRoom();
      });
    }
  }

  Future<void> _pollActiveRoom() async {
    final id = (_activeRoom?['id'] ?? '').toString();
    if (id.isEmpty) return;
    try {
      _polling = true;
      final res = await QuizRepository.instance.studyRoomStatus(id);
      _pollFailures = 0;
      if (!mounted || _activeRoom?['id'] != id || _busy) return;
      final r = res['room'];
      if (r is Map) {
        final roomMap = Map<String, dynamic>.from(r);
        _refresh(() {
          _activeRoom = roomMap;
        });
        if (roomMap['status'] == 'finished') {
          _pollTimer?.cancel();
          unawaited(_loadAll(silent: true));
        }
      }
    } catch (_) {
      if (_pollFailures < 3) _pollFailures++;
    } finally {
      _polling = false;
    }
  }

  Future<void> _loadAll({bool silent = false}) async {
    if (!silent) _refresh(() => _loading = true);
    try {
      final results = await Future.wait([
        QuizRepository.instance.studyRooms(),
        QuizRepository.instance
            .friends()
            .catchError((_) => <String, dynamic>{}),
        QuizRepository.instance
            .friendRequests()
            .catchError((_) => <String, dynamic>{}),
      ]);
      if (!mounted) return;
      final sr = results[0];
      final fr = results[1];
      final reqs = results[2];

      final roomsList = ((sr['rooms'] as List?) ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();

      final myCode =
          (context.read<AuthProvider>().user?.code ?? '').toLowerCase();
      Map<String, dynamic>? current;
      for (final r in roomsList) {
        if (r['status'] == 'finished') continue;
        final members = ((r['members'] as List?) ?? []).whereType<Map>();
        final me = members.cast<Map?>().firstWhere(
              (m) => (m?['code'] ?? '').toString().toLowerCase() == myCode,
              orElse: () => null,
            );
        if (me != null && me['status'] == 'active') {
          current = r;
          break;
        }
      }

      _refresh(() {
        _rooms = roomsList;
        _roomCursor = (sr['next'] ?? '').toString();
        _stats = (sr['stats'] is Map)
            ? Map<String, dynamic>.from(sr['stats'])
            : const {};
        _friends = ((fr['friends'] as List?) ?? [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        _incomingRequests = ((reqs['incoming'] as List?) ?? [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        if (current != null || _activeRoom?['status'] != 'finished') {
          _activeRoom = current;
          if (current != null) _soloTab = false;
        }
        _loading = false;
      });
      _syncPolling();
    } catch (e) {
      if (!mounted) return;
      _refresh(() => _loading = false);
      if (!silent) showAppToast(context, e.toString(), isError: true);
    }
  }

  Future<void> _moreRooms() async {
    if (_paging || _roomCursor.isEmpty) return;
    final cursor = _roomCursor;
    _refresh(() => _paging = true);
    try {
      final page = await QuizRepository.instance.studyRooms(after: cursor);
      if (!mounted || cursor != _roomCursor) return;
      final ids = _rooms.map((r) => r['id']).toSet();
      _refresh(() {
        for (final row in (page['rooms'] as List? ?? []).whereType<Map>()) {
          if (ids.add(row['id'])) _rooms.add(Map<String, dynamic>.from(row));
        }
        final code =
            (context.read<AuthProvider>().user?.code ?? '').toLowerCase();
        num seconds = 0;
        for (final room in _rooms) {
          for (final m in (room['members'] as List? ?? []).whereType<Map>()) {
            if (m['code']?.toString().toLowerCase() == code) {
              seconds += (m['durationSec'] as num?) ?? 0;
              break;
            }
          }
        }
        _stats = {
          'wins': _rooms
              .where((r) => r['winnerCode']?.toString().toLowerCase() == code)
              .length,
          'totalMinutes': (seconds / 60).round(),
          'totalRooms': _rooms.where((r) => r['status'] == 'finished').length,
        };
        _roomCursor = (page['next'] ?? '').toString();
      });
    } catch (e) {
      if (mounted) showAppToast(context, e.toString(), isError: true);
    } finally {
      if (mounted) _refresh(() => _paging = false);
    }
  }

  Future<void> _sendFriendRequest() async {
    final code = _friendIdCtrl.text.trim();
    if (code.isEmpty) {
      showAppToast(context, 'أدخل معرف (ID) الصديق أولاً', isError: true);
      return;
    }
    _refresh(() => _busy = true);
    try {
      await QuizRepository.instance.requestFriend(code);
      if (!mounted) return;
      _friendIdCtrl.clear();
      showAppToast(context, 'تم إرسال طلب الصداقة ✓');
      await _loadAll(silent: true);
    } catch (e) {
      if (mounted) showAppToast(context, e.toString(), isError: true);
    } finally {
      if (mounted) _refresh(() => _busy = false);
    }
  }

  Future<void> _respondFriend(String fromCode, bool accept) async {
    _refresh(() => _busy = true);
    try {
      await QuizRepository.instance.respondFriendRequest(fromCode, accept);
      if (!mounted) return;
      showAppToast(
          context, accept ? 'تمت الموافقة على الصداقة ✓' : 'تم رفض الطلب');
      await _loadAll(silent: true);
    } catch (e) {
      if (mounted) showAppToast(context, e.toString(), isError: true);
    } finally {
      if (mounted) _refresh(() => _busy = false);
    }
  }

  Future<void> _createGroupRoom() async {
    if (_selectedFriendCodes.isEmpty) {
      showAppToast(context, 'اختر صديقاً واحداً على الأقل (حتى 9 أصدقاء)',
          isError: true);
      return;
    }
    _refresh(() => _busy = true);
    try {
      final res = await QuizRepository.instance.createStudyRoom({
        'friendCodes': _selectedFriendCodes.toList(),
      });
      if (!mounted) return;
      final r = res['room'];
      if (r is Map) {
        _refresh(() {
          _activeRoom = Map<String, dynamic>.from(r);
          _selectedFriendCodes.clear();
        });
        _syncPolling();
        showAppToast(context, 'تم إنشاء الغرفة وإرسال الدعوات للأصدقاء ✓');
      }
    } catch (e) {
      if (mounted) showAppToast(context, e.toString(), isError: true);
    } finally {
      if (mounted) _refresh(() => _busy = false);
    }
  }

  Future<void> _startRandom1v1() async {
    _refresh(() => _busy = true);
    try {
      final res = await QuizRepository.instance.randomStudyRoom();
      if (!mounted) return;
      final r = res['room'];
      if (r is Map) {
        _refresh(() => _activeRoom = Map<String, dynamic>.from(r));
        _syncPolling();
        final matched = res['matched'] == true;
        showAppToast(
          context,
          matched
              ? 'تم العثور على شريك دراسة 1v1! بدأ العداد ⏱'
              : 'جاري البحث عن طالب 1v1 للدراسة معك…',
        );
      }
    } catch (e) {
      if (mounted) showAppToast(context, e.toString(), isError: true);
    } finally {
      if (mounted) _refresh(() => _busy = false);
    }
  }

  Future<void> _respondRoomInvite(String roomId, bool accept) async {
    _refresh(() => _busy = true);
    try {
      final res =
          await QuizRepository.instance.respondStudyRoom(roomId, accept);
      if (!mounted) return;
      final r = res['room'];
      if (accept && r is Map) {
        _refresh(() => _activeRoom = Map<String, dynamic>.from(r));
        _syncPolling();
        showAppToast(context, 'تم قبول الدعوة ودخول غرفة الدراسة ⏱');
      } else {
        showAppToast(context, 'تم رفض دعوة الغرفة');
        await _loadAll(silent: true);
      }
    } catch (e) {
      if (mounted) showAppToast(context, e.toString(), isError: true);
    } finally {
      if (mounted) _refresh(() => _busy = false);
    }
  }

  Future<bool> _leaveActiveRoom() async {
    final id = _activeRoom!['id'].toString();
    _refresh(() => _busy = true);
    try {
      final res = await QuizRepository.instance.leaveStudyRoom(id);
      if (!mounted || res['room'] is! Map) return false;
      final room = res['room'] as Map;
      _pollTimer?.cancel();
      _refresh(() => _activeRoom = null);
      final lost = (room['members'] as List).whereType<Map>().any((m) =>
          m['code'].toString().toLowerCase() == _clock.owner &&
          m['forfeited'] == true);
      if (lost) showAppToast(context, 'غادرت الغرفة وسُجّلت خسارتك');
      unawaited(_loadAll(silent: true));
      return true;
    } catch (e) {
      if (mounted) showAppToast(context, e.toString(), isError: true);
      return false;
    } finally {
      if (mounted) _refresh(() => _busy = false);
    }
  }
}
