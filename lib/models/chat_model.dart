class ChatRoom {
  final String id;
  final String name;
  final String kind; // 'd' for DM, '' or 'g' for group/staff, 'news'
  bool writable;

  ChatRoom({
    required this.id,
    required this.name,
    this.kind = '',
    this.writable = true,
  });

  factory ChatRoom.fromJson(Map<String, dynamic> j) => ChatRoom(
    id: (j['id'] ?? '').toString(),
    name: (j['name'] ?? '').toString(),
    kind: (j['k'] ?? '').toString(),
    writable: j['w'] != false,
  );
}

class ChatMessage {
  final String id;
  final String senderName;
  final String senderRole;
  final String senderCode;
  final String text;
  final String img;
  final int at;
  final int? ed;
  final Map<String, int> rx;
  final String myRx;
  final String replyTo;
  final bool read;
  final bool canAck;

  bool get wasEdited => (ed ?? 0) > 0;

  const ChatMessage({
    required this.id,
    required this.senderName,
    required this.senderRole,
    required this.senderCode,
    this.text = '',
    this.img = '',
    required this.at,
    this.ed,
    this.rx = const {},
    this.myRx = '',
    this.replyTo = '',
    this.read = false,
    this.canAck = false,
  });

  factory ChatMessage.fromJson(Map<String, dynamic> j) {
    final rxRaw = j['rx'];
    final rxMap = <String, int>{};
    if (rxRaw is Map) {
      rxRaw.forEach((k, v) {
        final count = (v as num?)?.toInt() ?? 0;
        if (count > 0) rxMap[k.toString()] = count;
      });
    }
    return ChatMessage(
      id: (j['id'] ?? '').toString(),
      senderName: (j['n'] ?? '').toString(),
      senderRole: (j['r'] ?? 'student').toString(),
      senderCode: (j['c'] ?? '').toString(),
      text: (j['t'] ?? '').toString(),
      img: (j['img'] ?? '').toString(),
      at: (j['at'] as num?)?.toInt() ?? 0,
      ed: (j['ed'] as num?)?.toInt(),
      rx: rxMap,
      myRx: (j['my'] ?? '').toString(),
      replyTo: (j['replyTo'] ?? '').toString(),
      read: j['read'] == true,
      canAck: j['canAck'] == true,
    );
  }
}

class UnreadRoomInfo {
  final int n;
  final int at;

  const UnreadRoomInfo({required this.n, required this.at});

  factory UnreadRoomInfo.fromJson(Map<String, dynamic> j) => UnreadRoomInfo(
    n: (j['n'] as num?)?.toInt() ?? 0,
    at: (j['at'] as num?)?.toInt() ?? 0,
  );
}
