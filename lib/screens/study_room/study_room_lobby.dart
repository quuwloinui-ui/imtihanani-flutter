part of 'study_room_screen.dart';

extension _StudyRoomLobby on StudyRoomState {
  Widget _roomBody(BuildContext context) {
    final c = context.watch<ThemeProvider>().colors(context);
    final myCode = (context.watch<AuthProvider>().user?.code ?? '')
        .toLowerCase();
    final myDisplayId = myCode.toUpperCase();

    final roomInvites = _rooms.where((r) {
      if (r['status'] == 'finished') return false;
      final members = ((r['members'] as List?) ?? []).whereType<Map>();
      return members.any(
        (m) =>
            (m['code'] ?? '').toString().toLowerCase() == myCode &&
            m['status'] == 'invited',
      );
    }).toList();

    return RefreshIndicator(
      onRefresh: _loadAll,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
        children: [
          // ─── التبديل الهادئ بين الدراسة الفردية والأونلاين ───
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: c.border, width: .5),
            ),
            child: Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () async {
                      if (await requestExit() && mounted) {
                        _refresh(() => _soloTab = true);
                      }
                    },
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: _soloTab ? c.primarySoft : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.person_outline_rounded,
                            size: 17,
                            color: _soloTab ? c.primary : c.muted,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'دراسة فردية',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                              color: _soloTab ? c.primary : c.text,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: InkWell(
                    onTap: () => _refresh(() => _soloTab = false),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: !_soloTab ? c.primarySoft : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.groups_outlined,
                            size: 17,
                            color: !_soloTab ? c.primary : c.muted,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'دراسة جماعية',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                              color: !_soloTab ? c.primary : c.text,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          if (_soloTab)
            ..._buildSoloStudyWidgets(c)
          else ...[
            // ─── بطاقة الملخص والإحصائيات ───
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: c.border, width: .5),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'غرفة الدراسة أونلاين',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                            color: c.text,
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: () {
                          Clipboard.setData(ClipboardData(text: myDisplayId));
                          showAppToast(context, 'تم نسخ معرفك: $myDisplayId');
                        },
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: c.bg,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: c.border, width: .5),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.copy_rounded,
                                size: 13,
                                color: c.primary,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                myDisplayId,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: c.text,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Divider(height: 1, color: c.border),
                  const SizedBox(height: 10),
                  const Text('إحصائيات الغرف المحمّلة'),
                  Row(
                    children: [
                      _StatPill(
                        label: 'الانتصارات',
                        value: '${_stats['wins'] ?? 0}',
                        colors: c,
                      ),
                      Container(width: 1, height: 26, color: c.border),
                      _StatPill(
                        label: 'دقائق الدراسة',
                        value: '${_stats['totalMinutes'] ?? 0} د',
                        colors: c,
                      ),
                      Container(width: 1, height: 26, color: c.border),
                      _StatPill(
                        label: 'الغرف المكتملة',
                        value: '${_stats['totalRooms'] ?? 0}',
                        colors: c,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            if (_loading)
              const Padding(
                padding: EdgeInsets.all(24),
                child: SkeletonCard(lines: 4),
              )
            else ...[
              if (_activeRoom != null) ...[
                _buildActiveRoomCard(c, _activeRoom!, myCode),
                const SizedBox(height: 12),
              ],

              // ─── دعوات الغرف الواردة ───
              if (!_inRoom && roomInvites.isNotEmpty) ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: c.primarySoft.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: c.primary.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.mail_outline_rounded,
                            size: 18,
                            color: c.primary,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'دعوات غرف الدراسة (${roomInvites.length})',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13.5,
                              color: c.text,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ...roomInvites.map(
                        (inv) => Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: c.surface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: c.border, width: .5),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      (inv['title'] ?? 'غرفة دراسة').toString(),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    Text(
                                      'من: ${inv['hostName']} (${(inv['members'] as List?)?.length ?? 1} طلاب)',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: c.muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'رفض',
                                onPressed: _busy
                                    ? null
                                    : () => _respondRoomInvite(
                                        inv['id'].toString(),
                                        false,
                                      ),
                                icon: Icon(Icons.close_rounded, color: c.no),
                              ),
                              ElevatedButton(
                                onPressed: _busy
                                    ? null
                                    : () => _respondRoomInvite(
                                        inv['id'].toString(),
                                        true,
                                      ),
                                style: ElevatedButton.styleFrom(
                                  minimumSize: const Size(0, 36),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                  ),
                                ),
                                child: const Text('دخول'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // ─── أزرار البدء (عندما لا توجد غرفة نشطة) ───
              if (_activeRoom == null ||
                  _activeRoom!['status'] == 'finished') ...[
                Card(
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(22),
                    side: BorderSide(color: c.border),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.bolt_rounded,
                              size: 19,
                              color: c.primary,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'دراسة عشوائية 1v1',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14.5,
                                color: c.text,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'ابحث عن طالب آخر الآن للدراسة معاً — من يبقى أخيراً يفوز.',
                          style: TextStyle(fontSize: 12.5, color: c.muted),
                        ),
                        const SizedBox(height: 10),
                        ElevatedButton.icon(
                          onPressed: _busy ? null : _startRandom1v1,
                          icon: const Icon(Icons.search_rounded, size: 18),
                          label: const Text('بحث عشوائي 1v1'),
                          style: ElevatedButton.styleFrom(
                            minimumSize: const Size(0, 44),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Card(
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(22),
                    side: BorderSide(color: c.border),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.groups_rounded,
                              size: 19,
                              color: c.primary,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'غرفة مع الأصدقاء',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14.5,
                                  color: c.text,
                                ),
                              ),
                            ),
                            StatusTag(
                              '${_selectedFriendCodes.length}/9',
                              tone: TagTone.primary,
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        if (_friends.isEmpty)
                          Text(
                            'أضف أصدقاءك بالأسفل أولاً ثم اختر حتى 9 أصدقاء.',
                            style: TextStyle(fontSize: 12.5, color: c.muted),
                          )
                        else ...[
                          Text(
                            'اختر الأصدقاء للدعوة:',
                            style: TextStyle(fontSize: 12, color: c.muted),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: _friends.map((f) {
                              final code = (f['code'] ?? '').toString();
                              final selected = _selectedFriendCodes.contains(
                                code,
                              );
                              return FilterChip(
                                selected: selected,
                                label: Text((f['name'] ?? '').toString()),
                                onSelected: (v) {
                                  _refresh(() {
                                    if (v) {
                                      if (_selectedFriendCodes.length >= 9) {
                                        showAppToast(
                                          context,
                                          'الحد الأقصى 10 طلاب بالغرفة (أنت + 9 أصدقاء)',
                                          isError: true,
                                        );
                                      } else {
                                        _selectedFriendCodes.add(code);
                                      }
                                    } else {
                                      _selectedFriendCodes.remove(code);
                                    }
                                  });
                                },
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 10),
                          ElevatedButton.icon(
                            onPressed: _busy ? null : _createGroupRoom,
                            icon: const Icon(Icons.send_rounded, size: 17),
                            label: const Text('إنشاء الغرفة وإرسال الدعوات'),
                            style: ElevatedButton.styleFrom(
                              minimumSize: const Size(0, 44),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // ─── إضافة صديق وطلبات الصداقة ───
              Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(22),
                  side: BorderSide(color: c.border),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.person_add_alt_1_rounded,
                            size: 18,
                            color: c.primary,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'إضافة صديق',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14.5,
                                color: c.text,
                              ),
                            ),
                          ),
                          if (_friends.isNotEmpty)
                            Text(
                              '${_friends.length} أصدقاء',
                              style: TextStyle(fontSize: 12, color: c.muted),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _friendIdCtrl,
                              decoration: const InputDecoration(
                                hintText: 'أدخل معرف الصديق (ID)…',
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton(
                            onPressed: _busy ? null : _sendFriendRequest,
                            style: ElevatedButton.styleFrom(
                              minimumSize: const Size(0, 44),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: const Text('إضافة'),
                          ),
                        ],
                      ),
                      if (_incomingRequests.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Text(
                          'طلبات صداقة واردة (${_incomingRequests.length})',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                            color: c.primary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        ..._incomingRequests.map((req) {
                          final code = (req['code'] ?? '').toString();
                          return ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.person_add_alt_1_rounded),
                            title: Text((req['name'] ?? '').toString()),
                            subtitle: Text(
                              code.toUpperCase(),
                              style: TextStyle(fontSize: 11, color: c.muted),
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: 'رفض',
                                  onPressed: _busy
                                      ? null
                                      : () => _respondFriend(code, false),
                                  icon: Icon(Icons.close_rounded, color: c.no),
                                ),
                                IconButton(
                                  tooltip: 'موافقة',
                                  onPressed: _busy
                                      ? null
                                      : () => _respondFriend(code, true),
                                  icon: Icon(
                                    Icons.check_circle_rounded,
                                    color: c.ok,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      ],
                    ],
                  ),
                ),
              ),

              // ─── سجل الغرف السابقة ───
              if (_rooms.any(
                (r) =>
                    r['status'] == 'finished' &&
                    !_hiddenRoomIds.contains((r['id'] ?? '').toString()),
              )) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'سجل الغرف السابقة',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          color: c.text,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _clearAllFinishedRooms,
                      icon: Icon(
                        Icons.delete_sweep_outlined,
                        size: 18,
                        color: c.muted,
                      ),
                      label: Text(
                        'مسح السجل',
                        style: TextStyle(fontSize: 12, color: c.muted),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ..._rooms
                    .where(
                      (r) =>
                          r['status'] == 'finished' &&
                          !_hiddenRoomIds.contains((r['id'] ?? '').toString()),
                    )
                    .map((r) {
                      final roomId = (r['id'] ?? '').toString();
                      final (winner, winnerCode) = _resolveWinner(r);
                      final wonByMe =
                          winnerCode.isNotEmpty &&
                          winnerCode.toLowerCase() == myCode;
                      final subtitleText = winner.isNotEmpty
                          ? (wonByMe ? 'فزت في هذه الجلسة' : 'الفائز: $winner')
                          : 'انتهت الجلسة';
                      return Card(
                        elevation: 0,
                        margin: const EdgeInsets.only(bottom: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: BorderSide(color: c.border),
                        ),
                        child: ListTile(
                          onTap: _inRoom
                              ? null
                              : () => _refresh(() => _activeRoom = r),
                          leading: Icon(
                            wonByMe
                                ? Icons.emoji_events_rounded
                                : Icons.history_rounded,
                            color: wonByMe ? c.gold : c.primary,
                          ),
                          title: Text(
                            (r['title'] ?? 'غرفة دراسة').toString(),
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                          subtitle: Text(
                            subtitleText,
                            style: TextStyle(fontSize: 12, color: c.muted),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              StatusTag(
                                wonByMe
                                    ? 'فزت'
                                    : (winner.isNotEmpty ? 'خسرت' : 'منتهية'),
                                tone: wonByMe ? TagTone.green : TagTone.neutral,
                              ),
                              if (roomId.isNotEmpty)
                                IconButton(
                                  tooltip: 'حذف الجلسة',
                                  icon: Icon(
                                    Icons.delete_outline_rounded,
                                    size: 19,
                                    color: c.muted,
                                  ),
                                  onPressed: () => _hideFinishedRoom(roomId),
                                ),
                            ],
                          ),
                        ),
                      );
                    }),
              ],
              if (_roomCursor.isNotEmpty)
                OutlinedButton(
                  onPressed: _paging ? null : _moreRooms,
                  child: Text(_paging ? 'جارٍ التحميل…' : 'عرض غرف أقدم'),
                ),
            ],
          ],
        ],
      ),
    );
  }
}
