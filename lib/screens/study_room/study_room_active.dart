part of 'study_room_screen.dart';

extension _StudyRoomActive on StudyRoomState {
  Widget _buildActiveRoomCard(
      AppThemeColors c, Map<String, dynamic> room, String myCode) {
    final status = (room['status'] ?? 'waiting').toString();
    final startedAt = (room['startedAt'] as num?)?.toInt();
    final elapsedSec = (status == 'active' && startedAt != null)
        ? ((_nowMs - startedAt) / 1000).floor().clamp(0, 86400)
        : 0;
    final members = ((room['members'] as List?) ?? [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    final (winnerName, resolvedWinnerCode) = _resolveWinner(room);
    final wonByMe = resolvedWinnerCode.isNotEmpty &&
        resolvedWinnerCode.toLowerCase() == myCode;

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: c.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                StatusTag(
                  status == 'active'
                      ? 'قيد الدراسة'
                      : (status == 'waiting' ? 'بانتظار الدخول' : 'انتهت'),
                  tone: status == 'active'
                      ? TagTone.green
                      : (status == 'waiting'
                          ? TagTone.orange
                          : TagTone.primary),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    (room['title'] ?? 'غرفة دراسة').toString(),
                    style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: c.text),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
              decoration: BoxDecoration(
                color: c.bg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: c.border),
              ),
              child: Column(
                children: [
                  Text(
                    status == 'waiting'
                        ? (room['mode'] == 'random1v1'
                            ? 'جاري البحث عن منافس 1v1…'
                            : 'بانتظار موافقة الأصدقاء…')
                        : (status == 'finished'
                            ? (winnerName.isNotEmpty
                                ? (wonByMe
                                    ? 'مبروك، أنت الفائز!'
                                    : 'الفائز: $winnerName')
                                : 'انتهت جلسة الدراسة')
                            : 'عداد الدراسة المباشر'),
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color:
                            status == 'finished' && wonByMe ? c.ok : c.muted),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _formatDuration(elapsedSec),
                    style: TextStyle(
                      fontSize: 36,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 2,
                      color: c.primary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'المشاركون (${members.length}/${room['maxMembers'] ?? 10})',
              style: TextStyle(
                  fontWeight: FontWeight.w800, fontSize: 13.5, color: c.text),
            ),
            const SizedBox(height: 8),
            ...members.map((m) {
              final mStatus = (m['status'] ?? '').toString();
              final joinedAt = (m['joinedAt'] as num?)?.toInt();
              final mSec =
                  mStatus == 'active' && status == 'active' && joinedAt != null
                      ? ((_nowMs - joinedAt) / 1000).floor().clamp(0, 86400)
                      : ((m['durationSec'] as num?)?.toInt() ?? 0);
              final statusLabel = switch (mStatus) {
                'active' => 'يدرس الآن',
                'invited' => 'بانتظار الموافقة',
                'rejected' => 'رفض الدعوة',
                'left' =>
                  m['forfeited'] == true ? 'خسر بالانسحاب' : 'غادر الغرفة',
                _ => mStatus,
              };
              return Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: c.bg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: c.border),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${m['name']}',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            statusLabel,
                            style: TextStyle(fontSize: 11.5, color: c.muted),
                          ),
                        ],
                      ),
                    ),
                    StatusTag(_formatDuration(mSec), tone: TagTone.primary),
                  ],
                ),
              );
            }),
            const SizedBox(height: 10),
            if (status != 'finished')
              OutlinedButton.icon(
                onPressed: _busy ? null : requestExit,
                icon: Icon(Icons.logout_rounded, color: c.no),
                label: Text(
                  status == 'waiting' ? 'إلغاء والرجوع' : 'خروج من الغرفة',
                  style: TextStyle(color: c.no, fontWeight: FontWeight.w700),
                ),
              )
            else
              ElevatedButton(
                onPressed: () => _refresh(() => _activeRoom = null),
                child: const Text('إغلاق وبدء غرفة جديدة'),
              ),
          ],
        ),
      ),
    );
  }
}
