// Kazeki Market — CS2 скин худалдааны апп (DartPad дээр ажиллах нэг файлт хувилбар)
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void main() {
  runApp(const KazekiApp());
}

class KazekiApp extends StatelessWidget {
  const KazekiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Kazeki Market',
      debugShowCheckedModeBanner: false,
      theme: KTheme.dark,
      home: ListenableBuilder(
        listenable: app,
        builder: (context, _) =>
            app.loggedIn ? const MainShell() : const LoginScreen(),
      ),
    );
  }
}

// ============================================================
// Өнгө, загвар, туслах функцууд
// ============================================================

class KColors {
  static const bg = Color(0xFF1A1D26);
  static const bgDark = Color(0xFF0E0F14);
  static const card = Color(0xFF14161D);
  static const panel = Color(0xFF1E212B);
  static const field = Color(0xFF191B25);
  static const green = Color(0xFF48A535);
  static const greenDark = Color(0xFF2A4A2C);
  static const greenText = Color(0xFF4CAF3A);
  static const red = Color(0xFFE53935);
  static const orange = Color(0xFFF0A020);
  static const textGrey = Color(0xFF8A8F9E);
  static const divider = Color(0xFF2A2D38);
  static const gold = Color(0xFFD4AF37);

  static const wearColors = [
    Color(0xFF2E8B14),
    Color(0xFF8BAA3A),
    Color(0xFFC8C015),
    Color(0xFFD08A10),
    Color(0xFFD02A10),
  ];
}

class KTheme {
  static ThemeData get dark => ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: KColors.bg,
        colorScheme: const ColorScheme.dark(
          primary: KColors.green,
          surface: KColors.bg,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: KColors.bgDark,
          elevation: 0,
        ),
        snackBarTheme: const SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
          backgroundColor: KColors.panel,
          contentTextStyle: TextStyle(color: Colors.white, fontSize: 15),
        ),
        useMaterial3: true,
      );
}

/// 1000000 -> "1,000,000₮"
String formatMnt(num value) {
  final neg = value < 0;
  final s = value.abs().round().toString();
  final buf = StringBuffer(neg ? '-' : '');
  for (int i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
    buf.write(s[i]);
  }
  return '$buf₮';
}

String _two(int n) => n.toString().padLeft(2, '0');

String fmtDate(DateTime d) =>
    '${d.year}.${_two(d.month)}.${_two(d.day)} ${_two(d.hour)}:${_two(d.minute)}';

void toast(BuildContext context, String msg) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg)));
}

/// 1 ам.доллар ≈ 2850₮ (жишиг ханш)
const int usdRate = 2850;

/// Зарах үеийн шимтгэл 5%
const double feeRate = 0.05;

// ============================================================
// Өгөгдлийн загвар (model)
// ============================================================

enum Wear { fn, mw, ft, ww, bs, none }

extension WearX on Wear {
  String get short => switch (this) {
        Wear.fn => 'FN',
        Wear.mw => 'MW',
        Wear.ft => 'FT',
        Wear.ww => 'WW',
        Wear.bs => 'BS',
        Wear.none => '',
      };

  String get full => switch (this) {
        Wear.fn => 'Шинэ',
        Wear.mw => 'Бага элэгдсэн',
        Wear.ft => 'Дунд элэгдсэн',
        Wear.ww => 'Их элэгдсэн',
        Wear.bs => 'Хэт элэгдсэн',
        Wear.none => '',
      };
}

enum ItemType { weapon, knife, container, charm, music }

extension ItemTypeX on ItemType {
  String get label => switch (this) {
        ItemType.weapon => 'Зэвсэг',
        ItemType.knife => 'Хутга',
        ItemType.container => 'Кейс',
        ItemType.charm => 'Чимэглэл',
        ItemType.music => 'Хөгжим',
      };

  IconData get icon => switch (this) {
        ItemType.weapon => Icons.sports_esports,
        ItemType.knife => Icons.content_cut,
        ItemType.container => Icons.inventory_2,
        ItemType.charm => Icons.key,
        ItemType.music => Icons.album,
      };
}

enum Rarity { consumer, industrial, milspec, restricted, classified, covert }

extension RarityX on Rarity {
  String get label => switch (this) {
        Rarity.consumer => 'Хэрэглээний зэрэг',
        Rarity.industrial => 'Үйлдвэрийн зэрэг',
        Rarity.milspec => 'Цэргийн зэрэг',
        Rarity.restricted => 'Хязгаарлагдмал',
        Rarity.classified => 'Нууцлагдсан',
        Rarity.covert => 'Онц нууц',
      };

  Color get color => switch (this) {
        Rarity.consumer => const Color(0xFFB0C3D9),
        Rarity.industrial => const Color(0xFF5E98D9),
        Rarity.milspec => const Color(0xFF4B69FF),
        Rarity.restricted => const Color(0xFF8847FF),
        Rarity.classified => const Color(0xFFD32CE6),
        Rarity.covert => const Color(0xFFEB4B4B),
      };
}

class Item {
  final String id;
  final String name;
  final ItemType type;
  final Wear wear;
  final Rarity rarity;
  final int price; // ₮
  final double steamPrice; // $
  final int changePercent;
  final double? floatValue;
  final int? paintSeed;
  final bool statTrak;
  final List<String> stickers;
  final String seller;
  final bool bargain; // үнэ тохирохыг зөвшөөрөх эсэх

  const Item({
    required this.id,
    required this.name,
    required this.type,
    required this.rarity,
    this.wear = Wear.none,
    this.price = 0,
    this.steamPrice = 0,
    this.changePercent = 0,
    this.floatValue,
    this.paintSeed,
    this.statTrak = false,
    this.stickers = const [],
    this.seller = 'kazeki',
    this.bargain = false,
  });

  IconData get icon => type.icon;
  Color get rarityColor => rarity.color;

  /// Steam үнээр тооцсон жишиг үнэ (₮)
  int get refPrice => (steamPrice * usdRate).round();

  String get subtitle =>
      wear == Wear.none ? rarity.label : '${wear.full} · ${rarity.label}';

  Item copyWith({int? price, String? seller, bool? bargain}) => Item(
        id: id,
        name: name,
        type: type,
        wear: wear,
        rarity: rarity,
        price: price ?? this.price,
        steamPrice: steamPrice,
        changePercent: changePercent,
        floatValue: floatValue,
        paintSeed: paintSeed,
        statTrak: statTrak,
        stickers: stickers,
        seller: seller ?? this.seller,
        bargain: bargain ?? this.bargain,
      );
}

class Txn {
  final String title;
  final int amount;
  final DateTime date;
  Txn(this.title, this.amount, this.date);
}

enum TradeKind { sell, buy, bargain }

extension TradeKindX on TradeKind {
  String get label => switch (this) {
        TradeKind.sell => 'Зарах',
        TradeKind.buy => 'Авах',
        TradeKind.bargain => 'Тохиролцоо',
      };

  IconData get icon => switch (this) {
        TradeKind.sell => Icons.upload,
        TradeKind.buy => Icons.download,
        TradeKind.bargain => Icons.handshake,
      };
}

enum TradeStatus { done, pending, rejected, cancelled }

extension TradeStatusX on TradeStatus {
  String get label => switch (this) {
        TradeStatus.done => 'Амжилттай',
        TradeStatus.pending => 'Хүлээгдэж буй',
        TradeStatus.rejected => 'Татгалзсан',
        TradeStatus.cancelled => 'Цуцалсан',
      };

  Color get color => switch (this) {
        TradeStatus.done => KColors.greenText,
        TradeStatus.pending => KColors.orange,
        TradeStatus.rejected => KColors.red,
        TradeStatus.cancelled => KColors.textGrey,
      };
}

class TradeRec {
  final TradeKind kind;
  final String itemName;
  final int price;
  TradeStatus status;
  final DateTime date;
  TradeRec(this.kind, this.itemName, this.price, this.status, this.date);
}

class BuyOrder {
  final String id;
  final String name;
  final int price;
  final int qty;
  final DateTime date;
  int filled = 0;
  bool cancelled = false;

  BuyOrder(this.id, this.name, this.price, this.qty, this.date);

  bool get active => !cancelled && filled < qty;

  String get statusLabel =>
      cancelled ? 'Цуцалсан' : (filled >= qty ? 'Биелсэн' : 'Идэвхтэй');

  Color get statusColor => cancelled
      ? KColors.textGrey
      : (filled >= qty ? KColors.greenText : KColors.orange);
}

class Msg {
  final String title;
  final String body;
  final DateTime date;
  bool read;
  Msg(this.title, this.body, this.date, {this.read = false});
}

// ============================================================
// Жишээ өгөгдөл
// ============================================================

const seedMarket = <Item>[
  Item(
    id: 'm1',
    name: 'Souvenir CZ75-Auto | Silver',
    type: ItemType.weapon,
    wear: Wear.fn,
    rarity: Rarity.industrial,
    price: 4900,
    steamPrice: 1.74,
    changePercent: -21,
    floatValue: 0.030047005042433,
    seller: 'hunter',
    bargain: true,
    stickers: [
      'BLAST.tv (Gold) | Paris 2',
      'Ancient (Gold) | Paris 2',
      'Heroic (Gold) | Paris 2',
      'Team Liquid (Gold) | Paris 2',
    ],
  ),
  Item(
    id: 'm2',
    name: 'Dreams & Nightmares Case',
    type: ItemType.container,
    rarity: Rarity.consumer,
    price: 2200,
    steamPrice: 0.75,
    changePercent: -18,
    seller: 'bataa',
  ),
  Item(
    id: 'm3',
    name: 'USP-S | Cyrex',
    type: ItemType.weapon,
    wear: Wear.ft,
    rarity: Rarity.restricted,
    price: 10000,
    steamPrice: 3.16,
    changePercent: -12,
    floatValue: 0.2411,
    seller: 'temuulen',
    bargain: true,
    stickers: ['Heroic | Katowice 2019'],
  ),
  Item(
    id: 'm4',
    name: 'AUG | Lapis Lazuli',
    type: ItemType.weapon,
    wear: Wear.mw,
    rarity: Rarity.restricted,
    price: 30000,
    steamPrice: 9.28,
    changePercent: -10,
    floatValue: 0.0912,
    seller: 'hunter',
  ),
  Item(
    id: 'm5',
    name: 'Charm | Titeenium AWP',
    type: ItemType.charm,
    rarity: Rarity.restricted,
    price: 10000,
    steamPrice: 3.04,
    changePercent: -8,
    seller: 'nomin',
    bargain: true,
  ),
  Item(
    id: 'm6',
    name: 'AWP | Worm God',
    type: ItemType.weapon,
    wear: Wear.ft,
    rarity: Rarity.restricted,
    price: 9990,
    steamPrice: 2.36,
    changePercent: 17,
    floatValue: 0.1802,
    seller: 'bataa',
  ),
  Item(
    id: 'm7',
    name: 'AWP | Atheris',
    type: ItemType.weapon,
    wear: Wear.ft,
    rarity: Rarity.restricted,
    price: 12500,
    steamPrice: 3.9,
    changePercent: 5,
    floatValue: 0.2210,
    seller: 'temuulen',
    bargain: true,
  ),
  Item(
    id: 'm8',
    name: 'AWP | Containment Breach',
    type: ItemType.weapon,
    wear: Wear.ft,
    rarity: Rarity.covert,
    price: 95000,
    steamPrice: 29.5,
    changePercent: -6,
    floatValue: 0.3011,
    seller: 'nomin',
  ),
];

/// Зах зээлд шинээр орж ирэх бараанууд
const seedPool = <Item>[
  Item(
    id: 'p1',
    name: 'AK-47 | Redline',
    type: ItemType.weapon,
    wear: Wear.ft,
    rarity: Rarity.classified,
    price: 51000,
    steamPrice: 18.5,
    changePercent: -4,
    floatValue: 0.2104,
    seller: 'zolboo',
    bargain: true,
  ),
  Item(
    id: 'p2',
    name: 'Recoil Case',
    type: ItemType.container,
    rarity: Rarity.consumer,
    price: 1200,
    steamPrice: 0.4,
    changePercent: -9,
    seller: 'bataa',
  ),
  Item(
    id: 'p3',
    name: 'Glock-18 | Water Elemental',
    type: ItemType.weapon,
    wear: Wear.ft,
    rarity: Rarity.classified,
    price: 9200,
    steamPrice: 3.1,
    changePercent: 3,
    floatValue: 0.1650,
    seller: 'nomin',
  ),
  Item(
    id: 'p4',
    name: 'AWP | Asiimov',
    type: ItemType.weapon,
    wear: Wear.ft,
    rarity: Rarity.covert,
    price: 265000,
    steamPrice: 95,
    changePercent: 6,
    floatValue: 0.2899,
    seller: 'zolboo',
    bargain: true,
  ),
  Item(
    id: 'p5',
    name: 'M4A1-S | Printstream',
    type: ItemType.weapon,
    wear: Wear.mw,
    rarity: Rarity.covert,
    price: 380000,
    steamPrice: 140,
    changePercent: -7,
    floatValue: 0.1104,
    statTrak: true,
    seller: 'hunter',
  ),
  Item(
    id: 'p6',
    name: '★ Karambit | Doppler',
    type: ItemType.knife,
    wear: Wear.fn,
    rarity: Rarity.covert,
    price: 2450000,
    steamPrice: 900,
    changePercent: -5,
    floatValue: 0.0102,
    seller: 'temuulen',
    bargain: true,
  ),
];

const seedInventory = <Item>[
  Item(
    id: 'i1',
    name: 'CZ75-Auto | Honey Paisley',
    type: ItemType.weapon,
    wear: Wear.ft,
    rarity: Rarity.consumer,
    steamPrice: 0.03,
    floatValue: 0.15103396773338318,
    paintSeed: 461,
  ),
  Item(
    id: 'i2',
    name: 'Music Kit | Denzel Curry, ULTIMATE',
    type: ItemType.music,
    rarity: Rarity.milspec,
    steamPrice: 1.2,
  ),
  Item(
    id: 'i3',
    name: '★ Stiletto Knife | Ultraviolet',
    type: ItemType.knife,
    wear: Wear.ft,
    rarity: Rarity.covert,
    steamPrice: 310,
    statTrak: true,
    floatValue: 0.27,
    paintSeed: 118,
  ),
];

// ============================================================
// Аппын нэгдсэн төлөв (данс, агуулах, арилжаа...)
// ============================================================

final app = AppState();

class AppState extends ChangeNotifier {
  bool loggedIn = false;
  String username = 'tugsuu';
  String email = '';
  String phone = '';
  final String steamId = '76561199282809455';

  int wallet = 0;
  int frozen = 0;
  int pending = 0;

  // Тохиргоо
  bool notify = true;
  bool showUsd = true;
  bool confirmBuy = true;

  final List<Item> market = [...seedMarket];
  final List<Item> _pool = [...seedPool];
  final List<Item> inventory = [...seedInventory];
  final List<Item> listings = [];
  final List<BuyOrder> orders = [];
  final Set<String> saved = {};
  final List<Txn> txns = [];
  final List<TradeRec> trades = [];
  final List<Msg> messages = [];
  final Map<Item, TradeRec> _listingRec = {};

  Timer? _ticker;
  int _seq = 0;
  final _rnd = math.Random();

  String _nextId() => 'x${++_seq}';

  // ---- Тооцоолол ----
  int get unread => messages.where((m) => !m.read).length;
  int get doneTrades =>
      trades.where((t) => t.status == TradeStatus.done).length;
  int get points => doneTrades * 10;
  int get level => 1 + points ~/ 50;
  int get activeOrders => orders.where((o) => o.active).length;

  String get tradeRate {
    final closed = trades.where((t) => t.status != TradeStatus.pending).length;
    if (closed == 0) return '--';
    return '${(doneTrades * 100 / closed).round()}%';
  }

  int instantPrice(Item it) => math.max(100, (it.refPrice * 0.85).round());

  void update(VoidCallback f) {
    f();
    notifyListeners();
  }

  void _msg(String title, String body) {
    messages.insert(0, Msg(title, body, DateTime.now(), read: !notify));
  }

  void _txn(String title, int amount) {
    txns.insert(0, Txn(title, amount, DateTime.now()));
  }

  // ---- Нэвтрэх ----
  void login(String name) {
    if (name.trim().isNotEmpty) username = name.trim();
    loggedIn = true;
    if (messages.isEmpty) {
      _msg('Тавтай морил!',
          'Kazeki Market-д тавтай морил, $username. Эхлээд профайлаас дансаа цэнэглээрэй.');
    }
    _ticker?.cancel();
    // 30 секунд тутамд зах зээлд шинэ бараа нэмэгдэнэ
    _ticker = Timer.periodic(const Duration(seconds: 30), (_) => refreshMarket());
    notifyListeners();
  }

  void logout() {
    _ticker?.cancel();
    loggedIn = false;
    notifyListeners();
  }

  void updateProfile(String name, String mail, String tel) {
    if (name.trim().isNotEmpty) username = name.trim();
    email = mail.trim();
    phone = tel.trim();
    notifyListeners();
  }

  void markAllRead() {
    if (unread == 0) return;
    for (final m in messages) {
      m.read = true;
    }
    notifyListeners();
  }

  void toggleSaved(String id) {
    if (!saved.remove(id)) saved.add(id);
    notifyListeners();
  }

  // ---- Зах зээл ----
  bool refreshMarket() {
    if (_pool.isEmpty) return false;
    market.insert(0, _pool.removeAt(0));
    _matchOrders();
    notifyListeners();
    return true;
  }

  // ---- Данс ----
  void deposit(int amount) {
    wallet += amount;
    _txn('Данс цэнэглэлт', amount);
    _msg('Данс цэнэглэгдлээ', '${formatMnt(amount)} таны дансанд орлоо.');
    _matchOrders();
    notifyListeners();
  }

  String? withdraw(int amount) {
    if (amount <= 0) return 'Дүн буруу байна';
    if (amount > wallet) return 'Үлдэгдэл хүрэлцэхгүй байна';
    wallet -= amount;
    _txn('Мөнгө татсан', -amount);
    notifyListeners();
    return null;
  }

  // ---- Худалдан авах ----
  String? buy(Item item, {int? price, TradeKind kind = TradeKind.buy}) {
    final p = price ?? item.price;
    if (!market.contains(item)) return 'Энэ бараа аль хэдийн зарагдсан байна';
    if (wallet < p) {
      return 'Үлдэгдэл хүрэлцэхгүй. ${formatMnt(p - wallet)} дутуу байна.';
    }
    wallet -= p;
    market.remove(item);
    saved.remove(item.id);
    inventory.insert(0, item.copyWith(price: 0, seller: username));
    _txn('Худалдан авалт: ${item.name}', -p);
    trades.insert(0, TradeRec(kind, item.name, p, TradeStatus.done, DateTime.now()));
    _msg('Худалдан авалт амжилттай', '${item.name} таны агуулахад орлоо.');
    notifyListeners();
    return null;
  }

  /// Үнэ санал болгох. Зарах үнийн 90%-аас дээш бол худалдагч зөвшөөрнө.
  (bool, String) offer(Item item, int price) {
    if (price <= 0) return (false, 'Үнэ оруулна уу');
    final min = (item.price * 0.9).ceil();
    if (price >= min) {
      final err = buy(item, price: price, kind: TradeKind.bargain);
      if (err != null) return (false, err);
      return (true, 'Худалдагч зөвшөөрлөө! ${formatMnt(price)}-өөр авлаа.');
    }
    trades.insert(0,
        TradeRec(TradeKind.bargain, item.name, price, TradeStatus.rejected, DateTime.now()));
    _msg('Санал татгалзсан', '${item.name}: ${formatMnt(price)} саналыг худалдагч хүлээж аваагүй.');
    notifyListeners();
    return (false, 'Худалдагч татгалзлаа. ${formatMnt(min)}-аас дээш санал болгоно уу.');
  }

  // ---- Зарах ----
  void listItem(Item item, int price, bool bargain) {
    inventory.remove(item);
    final l = item.copyWith(price: price, seller: username, bargain: bargain);
    listings.insert(0, l);
    final rec = TradeRec(TradeKind.sell, item.name, price, TradeStatus.pending, DateTime.now());
    trades.insert(0, rec);
    _listingRec[l] = rec;
    notifyListeners();

    // Жишиг үнээс 30%-аас ихгүй бол хэдэн секундын дараа худалдан авагч олдоно
    final ref = item.refPrice;
    if (ref == 0 || price <= ref * 1.3) {
      Timer(Duration(seconds: 6 + _rnd.nextInt(6)), () => _sold(l));
    }
  }

  void _sold(Item l) {
    if (!listings.contains(l)) return;
    listings.remove(l);
    final rec = _listingRec.remove(l);
    rec?.status = TradeStatus.done;
    final income = (l.price * (1 - feeRate)).floor();
    pending += income;
    _msg('Бараа зарагдлаа',
        '${l.name} ${formatMnt(l.price)}-өөр зарагдлаа. ${formatMnt(income)} удахгүй дансанд орно.');
    notifyListeners();
    Timer(const Duration(seconds: 5), () {
      pending -= income;
      wallet += income;
      _txn('Борлуулалт: ${l.name}', income);
      notifyListeners();
    });
  }

  void cancelListing(Item l) {
    if (!listings.remove(l)) return;
    _listingRec.remove(l)?.status = TradeStatus.cancelled;
    inventory.insert(0, l.copyWith(price: 0));
    notifyListeners();
  }

  void quickSell(Item it) {
    if (!inventory.remove(it)) return;
    final p = instantPrice(it);
    wallet += p;
    _txn('Шууд борлуулалт: ${it.name}', p);
    trades.insert(0, TradeRec(TradeKind.sell, it.name, p, TradeStatus.done, DateTime.now()));
    _msg('Шууд зарагдлаа', '${it.name} ${formatMnt(p)}-өөр зарагдлаа.');
    notifyListeners();
  }

  // ---- Авах захиалга ----
  String? placeOrder(String name, int price, int qty) {
    if (name.trim().isEmpty) return 'Барааны нэр оруулна уу';
    if (price < 100) return 'Хамгийн бага үнэ 100₮';
    if (qty < 1) return 'Тоо ширхэг 1-ээс их байх ёстой';
    final total = price * qty;
    if (wallet < total) {
      return 'Захиалгын дүн ${formatMnt(total)}. Үлдэгдэл хүрэлцэхгүй байна.';
    }
    wallet -= total;
    frozen += total;
    _txn('Захиалгын барьцаа: ${name.trim()}', -total);
    orders.insert(0, BuyOrder(_nextId(), name.trim(), price, qty, DateTime.now()));
    _matchOrders();
    notifyListeners();
    return null;
  }

  void cancelOrder(BuyOrder o) {
    if (!o.active) return;
    final back = (o.qty - o.filled) * o.price;
    o.cancelled = true;
    frozen -= back;
    wallet += back;
    _txn('Захиалга цуцалсан: ${o.name}', back);
    notifyListeners();
  }

  /// Идэвхтэй захиалгад тохирох бараа зах зээлд байвал автоматаар авна
  void _matchOrders() {
    for (final o in orders.where((o) => o.active)) {
      final q = o.name.toLowerCase();
      final matches = market
          .where((m) => m.name.toLowerCase().contains(q) && m.price <= o.price)
          .toList();
      for (final m in matches) {
        if (!o.active) break;
        market.remove(m);
        saved.remove(m.id);
        o.filled++;
        frozen -= o.price;
        final refund = o.price - m.price;
        if (refund > 0) {
          wallet += refund;
          _txn('Захиалгын зөрүү буцаалт', refund);
        }
        inventory.insert(0, m.copyWith(price: 0, seller: username));
        trades.insert(0, TradeRec(TradeKind.buy, m.name, m.price, TradeStatus.done, DateTime.now()));
        _msg('Захиалга биелэв', '${m.name} ${formatMnt(m.price)}-өөр автоматаар авагдлаа.');
      }
    }
  }
}

/// Аппын төлөв өөрчлөгдөхөд дэлгэцийг шинэчилнэ
mixin AppAware<T extends StatefulWidget> on State<T> {
  @override
  void initState() {
    super.initState();
    app.addListener(_onApp);
  }

  void _onApp() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    app.removeListener(_onApp);
    super.dispose();
  }
}

// ============================================================
// Нийтлэг widget-үүд
// ============================================================

class KazekiLogo extends StatelessWidget {
  final double size;
  final bool withText;
  const KazekiLogo({super.key, this.size = 32, this.withText = false});

  @override
  Widget build(BuildContext context) {
    final mark = SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _LogoPainter()),
    );
    if (!withText) return mark;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        mark,
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'KAZEKI',
              style: TextStyle(
                fontSize: size * 0.62,
                height: 1,
                fontWeight: FontWeight.w900,
                fontStyle: FontStyle.italic,
                color: Colors.white,
              ),
            ),
            Text(
              'Зах зээл',
              style: TextStyle(
                fontSize: size * 0.4,
                height: 1.1,
                fontStyle: FontStyle.italic,
                color: Colors.white70,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Kazeki лого (128x128 SVG-ээс хөрвүүлсэн)
class _LogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 128;
    canvas.save();
    canvas.scale(k, k);

    // Дэвсгэр
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(0, 0, 128, 128), const Radius.circular(28)),
      Paint()..color = const Color(0xFF1E212B),
    );
    // Алтан хүрээ
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(3, 3, 122, 122), const Radius.circular(25)),
      Paint()
        ..color = KColors.gold.withOpacity(0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    // Ногоон K
    final kPath = Path()
      ..moveTo(36, 32)
      ..lineTo(52, 32)
      ..lineTo(52, 58)
      ..lineTo(78, 32)
      ..lineTo(98, 32)
      ..lineTo(68, 62)
      ..lineTo(99, 96)
      ..lineTo(78, 96)
      ..lineTo(54, 70)
      ..lineTo(52, 72)
      ..lineTo(52, 96)
      ..lineTo(36, 96)
      ..close();
    canvas.drawPath(kPath, Paint()..color = KColors.green);
    // Алтан зураас
    final accent = Path()
      ..moveTo(76, 64)
      ..lineTo(96, 44)
      ..lineTo(96, 58)
      ..lineTo(84, 70)
      ..close();
    canvas.drawPath(accent, Paint()..color = KColors.gold);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Элэгдлийн (float) өнгөт шугам
class WearBar extends StatelessWidget {
  final double value;
  final double height;
  const WearBar({super.key, required this.value, this.height = 6});

  static const _stops = [0.07, 0.15, 0.38, 0.45, 1.0];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final w = c.maxWidth;
        double prev = 0;
        return SizedBox(
          height: height + 8,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                top: 8,
                left: 0,
                right: 0,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(height),
                  child: Row(
                    children: List.generate(5, (i) {
                      final seg = _stops[i] - prev;
                      prev = _stops[i];
                      return Expanded(
                        flex: (seg * 1000).round(),
                        child: Container(
                          height: height,
                          color: KColors.wearColors[i],
                        ),
                      );
                    }),
                  ),
                ),
              ),
              Positioned(
                left: value.clamp(0.0, 1.0).toDouble() * w - 6,
                top: 0,
                child: const Icon(
                  Icons.arrow_drop_down,
                  size: 14,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class ChangeBadge extends StatelessWidget {
  final int percent;
  final double fontSize;
  const ChangeBadge({super.key, required this.percent, this.fontSize = 14});

  @override
  Widget build(BuildContext context) {
    final down = percent < 0;
    final color = down ? KColors.greenText : KColors.red;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.18),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            down ? Icons.arrow_drop_down : Icons.arrow_drop_up,
            color: color,
            size: fontSize + 4,
          ),
          Text(
            '$percent%',
            style: TextStyle(color: color, fontSize: fontSize),
          ),
        ],
      ),
    );
  }
}

class StatusChip extends StatelessWidget {
  final String label;
  final Color color;
  const StatusChip(this.label, this.color, {super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(label, style: TextStyle(color: color, fontSize: 12)),
    );
  }
}

class KTopBar extends StatelessWidget implements PreferredSizeWidget {
  final List<String> tabs;
  final int selected;
  final ValueChanged<int> onTap;
  final List<Widget> actions;

  const KTopBar({
    super.key,
    required this.tabs,
    required this.selected,
    required this.onTap,
    this.actions = const [],
  });

  @override
  Size get preferredSize => const Size.fromHeight(64);

  @override
  Widget build(BuildContext context) {
    return Container(
      color: KColors.bgDark,
      padding: EdgeInsets.only(
        top: MediaQuery.of(context).padding.top,
        left: 16,
        right: 8,
      ),
      height: preferredSize.height + MediaQuery.of(context).padding.top,
      child: Row(
        children: [
          const KazekiLogo(size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: List.generate(tabs.length, (i) {
                  final active = i == selected;
                  return GestureDetector(
                    onTap: () => onTap(i),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Text(
                        tabs[i],
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: active ? FontWeight.w700 : FontWeight.w400,
                          color: active ? Colors.white : KColors.textGrey,
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),
          ),
          ...actions,
        ],
      ),
    );
  }
}

class GameSelector extends StatelessWidget {
  const GameSelector({super.key});

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      color: KColors.card,
      onSelected: (v) {
        if (v != 'cs2') toast(context, 'Одоогоор зөвхөн CS2 дэмжигдэнэ');
      },
      itemBuilder: (_) => const [
        PopupMenuItem(value: 'cs2', child: Text('CS2')),
        PopupMenuItem(value: 'dota2', child: Text('Dota 2 (тун удахгүй)')),
      ],
      child: const Row(
        children: [
          Icon(Icons.directions_run, color: Colors.white, size: 22),
          SizedBox(width: 4),
          Text(
            'CS2',
            style: TextStyle(fontWeight: FontWeight.w700, color: Colors.white),
          ),
          Icon(Icons.arrow_drop_down, color: Colors.white),
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  final String text;
  final IconData icon;
  const EmptyState({super.key, this.text = 'Мэдээлэл алга', this.icon = Icons.inbox});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 96,
              height: 72,
              decoration: BoxDecoration(
                color: KColors.green.withOpacity(0.8),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, size: 42, color: Colors.white),
            ),
            const SizedBox(height: 16),
            Text(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(color: KColors.textGrey, fontSize: 18),
            ),
          ],
        ),
      ),
    );
  }
}

Widget kInput(
  TextEditingController c,
  String hint, {
  bool number = false,
  ValueChanged<String>? onChanged,
}) =>
    TextField(
      controller: c,
      onChanged: onChanged,
      keyboardType: number ? TextInputType.number : TextInputType.text,
      inputFormatters: number ? [FilteringTextInputFormatter.digitsOnly] : null,
      decoration: InputDecoration(
        hintText: hint,
        filled: true,
        fillColor: KColors.field,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
      ),
    );

class ItemCard extends StatelessWidget {
  final Item item;
  final VoidCallback? onTap;
  final bool showPrice;
  final String? badge;

  const ItemCard({
    super.key,
    required this.item,
    this.onTap,
    this.showPrice = true,
    this.badge,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          gradient: RadialGradient(
            center: const Alignment(0, -0.4),
            radius: 0.9,
            colors: [item.rarityColor.withOpacity(0.28), KColors.card],
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 34, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Center(
                      child: Icon(
                        item.icon,
                        size: 72,
                        color: Colors.white.withOpacity(0.85),
                      ),
                    ),
                  ),
                  if (item.stickers.isNotEmpty)
                    Row(
                      children: item.stickers
                          .take(4)
                          .map(
                            (_) => const Padding(
                              padding: EdgeInsets.only(right: 6),
                              child: Icon(Icons.shield, size: 18, color: KColors.gold),
                            ),
                          )
                          .toList(),
                    ),
                  if (item.floatValue != null)
                    WearBar(value: item.floatValue!, height: 5),
                  const SizedBox(height: 6),
                  Text(
                    item.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                  ),
                  if (badge != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        badge!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: KColors.orange, fontSize: 12),
                      ),
                    ),
                  if (showPrice) ...[
                    const SizedBox(height: 2),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: FittedBox(
                            alignment: Alignment.centerLeft,
                            fit: BoxFit.scaleDown,
                            child: Text(
                              formatMnt(item.price),
                              style: const TextStyle(
                                color: KColors.greenText,
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                        if (app.showUsd && item.steamPrice > 0)
                          Text(
                            '\$${item.steamPrice.toStringAsFixed(2)}',
                            style: const TextStyle(color: KColors.textGrey, fontSize: 12),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Row(
                children: [
                  if (item.wear != Wear.none)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: KColors.bgDark,
                        border: Border(
                          left: BorderSide(color: item.rarityColor, width: 4),
                        ),
                      ),
                      child: Text(item.wear.short, style: const TextStyle(fontSize: 13)),
                    ),
                  if (item.statTrak)
                    Container(
                      margin: const EdgeInsets.only(left: 6),
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                      color: KColors.bgDark,
                      child: const Row(
                        children: [
                          Icon(Icons.star, size: 14, color: Color(0xFF9C27B0)),
                          SizedBox(width: 2),
                          Text(
                            'ST™',
                            style: TextStyle(
                              color: Colors.orange,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  const Spacer(),
                  if (showPrice && item.changePercent != 0)
                    ChangeBadge(percent: item.changePercent, fontSize: 13),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ItemGrid extends StatelessWidget {
  final List<Item> items;
  final double aspect;
  final bool showPrice;
  final void Function(Item) onTap;
  final String? Function(Item)? badge;

  const ItemGrid({
    super.key,
    required this.items,
    required this.onTap,
    this.aspect = 0.72,
    this.showPrice = true,
    this.badge,
  });

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      padding: const EdgeInsets.all(12),
      physics: const AlwaysScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: aspect,
      ),
      itemCount: items.length,
      itemBuilder: (_, i) => ItemCard(
        item: items[i],
        showPrice: showPrice,
        badge: badge?.call(items[i]),
        onTap: () => onTap(items[i]),
      ),
    );
  }
}

class TradeTile extends StatelessWidget {
  final TradeRec t;
  const TradeTile(this.t, {super.key});

  @override
  Widget build(BuildContext context) {
    return Card(
      color: KColors.card,
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: KColors.panel,
          child: Icon(t.kind.icon, color: Colors.white, size: 20),
        ),
        title: Text(t.itemName, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          '${t.kind.label} · ${fmtDate(t.date)}',
          style: const TextStyle(color: KColors.textGrey, fontSize: 12),
        ),
        trailing: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(formatMnt(t.price), style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            StatusChip(t.status.label, t.status.color),
          ],
        ),
      ),
    );
  }
}

/// Үнийн түүхийн жижиг график
class _SparkPainter extends CustomPainter {
  final List<double> pts;
  final Color color;
  _SparkPainter(this.pts, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    if (pts.length < 2) return;
    final mn = pts.reduce(math.min);
    final mx = pts.reduce(math.max);
    final range = (mx - mn) == 0 ? 1.0 : (mx - mn);
    final path = Path();
    for (var i = 0; i < pts.length; i++) {
      final x = size.width * i / (pts.length - 1);
      final y = size.height - (pts[i] - mn) / range * (size.height - 8) - 4;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    final fill = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(fill, Paint()..color = color.withOpacity(0.15));
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
  }

  @override
  bool shouldRepaint(covariant _SparkPainter old) => old.pts != pts;
}

List<double> priceHistory(Item item) {
  final r = math.Random(item.id.hashCode);
  final start = item.price / (1 + item.changePercent / 100);
  return List.generate(14, (i) {
    final t = i / 13;
    final base = start + (item.price - start) * t;
    final noise = (i == 0 || i == 13) ? 0.0 : (r.nextDouble() - 0.5) * item.price * 0.06;
    return base + noise;
  });
}

// ============================================================
// Нийтлэг цонхнууд (данс, захиалга)
// ============================================================

Future<void> showMoneyDialog(BuildContext context, {required bool deposit}) async {
  final c = TextEditingController();
  final amount = await showDialog<int>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: KColors.card,
      title: Text(deposit ? 'Данс цэнэглэх' : 'Мөнгө татах'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            deposit
                ? 'Жишээ горим: бодит төлбөр хийгдэхгүй.'
                : 'Боломжит үлдэгдэл: ${formatMnt(app.wallet)}',
            style: const TextStyle(color: KColors.textGrey),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: c,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(labelText: 'Дүн', suffixText: '₮'),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final v in [10000, 50000, 100000, 500000])
                ActionChip(
                  label: Text(formatMnt(v)),
                  onPressed: () {
                    c.text = '$v';
                  },
                ),
            ],
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Болих')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: KColors.green),
          onPressed: () => Navigator.pop(ctx, int.tryParse(c.text)),
          child: Text(deposit ? 'Цэнэглэх' : 'Татах',
              style: const TextStyle(color: Colors.white)),
        ),
      ],
    ),
  );
  if (amount == null || amount <= 0) return;
  String? err;
  if (deposit) {
    app.deposit(amount);
  } else {
    err = app.withdraw(amount);
  }
  if (!context.mounted) return;
  toast(context,
      err ?? (deposit ? '${formatMnt(amount)} цэнэглэгдлээ' : '${formatMnt(amount)} татагдлаа'));
}

Future<void> showOrderSheet(BuildContext context, {String name = '', int? price}) async {
  final nameC = TextEditingController(text: name);
  final priceC = TextEditingController(text: price?.toString() ?? '');
  final qtyC = TextEditingController(text: '1');
  String? error;

  final ok = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: KColors.bgDark,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSt) {
        final total = (int.tryParse(priceC.text) ?? 0) * (int.tryParse(qtyC.text) ?? 0);
        return Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Захиалга өгөх',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              const Text(
                'Таны үнээс хямд тохирох бараа гарвал автоматаар худалдаж авна. Захиалгын дүн барьцаалагдана.',
                textAlign: TextAlign.center,
                style: TextStyle(color: KColors.textGrey, fontSize: 14),
              ),
              const SizedBox(height: 16),
              kInput(nameC, 'Барааны нэр (жишээ: AWP)'),
              const SizedBox(height: 12),
              kInput(priceC, 'Нэгж үнэ ₮', number: true, onChanged: (_) => setSt(() {})),
              const SizedBox(height: 12),
              kInput(qtyC, 'Тоо ширхэг', number: true, onChanged: (_) => setSt(() {})),
              const SizedBox(height: 12),
              Text(
                'Нийт барьцаа: ${formatMnt(total)}  ·  Үлдэгдэл: ${formatMnt(app.wallet)}',
                style: const TextStyle(color: KColors.textGrey),
              ),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(error!, style: const TextStyle(color: KColors.red)),
                ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () {
                  final err = app.placeOrder(
                    nameC.text,
                    int.tryParse(priceC.text) ?? 0,
                    int.tryParse(qtyC.text) ?? 0,
                  );
                  if (err != null) {
                    setSt(() {
                      error = err;
                    });
                  } else {
                    Navigator.pop(ctx, true);
                  }
                },
                style: FilledButton.styleFrom(
                  backgroundColor: KColors.green,
                  minimumSize: const Size.fromHeight(52),
                ),
                child: const Text('Захиалах', style: TextStyle(color: Colors.white, fontSize: 17)),
              ),
            ],
          ),
        );
      },
    ),
  );
  if (ok == true && context.mounted) toast(context, 'Захиалга үүслээ');
}

// ============================================================
// Нэвтрэх дэлгэц
// ============================================================

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _c = TextEditingController(text: app.username);
  bool _loading = false;

  Future<void> _login() async {
    setState(() => _loading = true);
    await Future.delayed(const Duration(milliseconds: 700));
    app.login(_c.text);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KColors.bgDark,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(child: KazekiLogo(size: 72, withText: true)),
                  const SizedBox(height: 16),
                  const Text(
                    'CS2 скин худалдах, худалдан авах, арилжаалах монгол зах зээл',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: KColors.textGrey, fontSize: 16),
                  ),
                  const SizedBox(height: 36),
                  kInput(_c, 'Хэрэглэгчийн нэр'),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: _loading ? null : _login,
                    style: FilledButton.styleFrom(
                      backgroundColor: KColors.green,
                      minimumSize: const Size.fromHeight(54),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    icon: _loading
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.login, color: Colors.white),
                    label: const Text(
                      'Steam-ээр нэвтрэх',
                      style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Жишээ горим: бодит Steam холболт, төлбөр хийгдэхгүй.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: KColors.textGrey, fontSize: 13),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================
// Доод навигаци
// ============================================================

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> with AppAware<MainShell> {
  int _index = 0;

  final _pages = const [
    HomeScreen(),
    InventoryScreen(),
    TradeScreen(),
    BuyOrderScreen(),
    ProfileScreen(),
  ];

  static const _items = [
    (Icons.home_outlined, 'Нүүр'),
    (Icons.inventory_2_outlined, 'Агуулах'),
    (Icons.show_chart, 'Арилжаа'),
    (Icons.shopping_cart_outlined, 'Захиалга'),
    (Icons.person_outline, 'Профайл'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _index, children: _pages),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: Colors.black,
          border: Border(top: BorderSide(color: KColors.greenDark, width: 2)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 68,
            child: Row(
              children: List.generate(_items.length, (i) {
                final active = i == _index;
                final color = active ? KColors.greenText : Colors.white;
                final count = i == 4 ? app.unread : 0;
                return Expanded(
                  child: InkWell(
                    onTap: () => setState(() => _index = i),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Icon(_items[i].$1, color: color, size: 28),
                            if (count > 0)
                              Positioned(
                                right: -8,
                                top: -4,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                  decoration: BoxDecoration(
                                    color: KColors.red,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    '$count',
                                    style: const TextStyle(fontSize: 10, color: Colors.white),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(_items[i].$2, style: TextStyle(color: color, fontSize: 12)),
                      ],
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================
// Нүүр: зах зээл
// ============================================================

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with AppAware<HomeScreen> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  int _tab = 0;
  FilterState _filter = const FilterState();

  List<Item> get _items {
    final f = _filter;
    final q = f.query.toLowerCase();
    final list = app.market.where((e) {
      if (q.isNotEmpty && !e.name.toLowerCase().contains(q)) return false;
      if (f.minPrice != null && e.price < f.minPrice!) return false;
      if (f.maxPrice != null && e.price > f.maxPrice!) return false;
      if (f.wears.isNotEmpty && !f.wears.contains(e.wear)) return false;
      if (f.types.isNotEmpty && !f.types.contains(e.type)) return false;
      if (f.rarities.isNotEmpty && !f.rarities.contains(e.rarity)) return false;
      if (f.statTrakOnly && !e.statTrak) return false;
      if (f.stickersOnly && e.stickers.isEmpty) return false;
      if (f.bargainOnly && !e.bargain) return false;
      if (_tab == 1 && e.changePercent >= 0) return false;
      return true;
    }).toList();

    if (_tab == 1 || f.sort == SortType.discount) {
      list.sort((a, b) => a.changePercent.compareTo(b.changePercent));
    } else if (f.sort == SortType.priceAsc) {
      list.sort((a, b) => a.price.compareTo(b.price));
    } else if (f.sort == SortType.priceDesc) {
      list.sort((a, b) => b.price.compareTo(a.price));
    }
    return list;
  }

  Future<void> _refresh() async {
    await Future.delayed(const Duration(milliseconds: 600));
    final added = app.refreshMarket();
    if (!mounted) return;
    toast(context, added ? 'Шинэ бараа нэмэгдлээ' : 'Шинэ бараа алга');
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return Scaffold(
      key: _scaffoldKey,
      appBar: KTopBar(
        tabs: const ['Зах зээл', 'Хямд үнэ'],
        selected: _tab,
        onTap: (i) => setState(() => _tab = i),
        actions: [
          const GameSelector(),
          IconButton(
            icon: Icon(Icons.tune, color: _filter.isActive ? KColors.greenText : Colors.white),
            onPressed: () => _scaffoldKey.currentState?.openEndDrawer(),
          ),
        ],
      ),
      endDrawer: FilterDrawer(
        initial: _filter,
        onApply: (f) => setState(() => _filter = f),
      ),
      body: Column(
        children: [
          if (_filter.isActive)
            Container(
              color: KColors.panel,
              padding: const EdgeInsets.only(left: 16, right: 8),
              child: Row(
                children: [
                  const Icon(Icons.filter_alt, size: 18, color: KColors.greenText),
                  const SizedBox(width: 8),
                  Expanded(child: Text('Шүүлтүүр идэвхтэй · ${items.length} бараа')),
                  TextButton(
                    onPressed: () => setState(() => _filter = const FilterState()),
                    child: const Text('Цэвэрлэх'),
                  ),
                ],
              ),
            ),
          Expanded(
            child: RefreshIndicator(
              color: KColors.green,
              onRefresh: _refresh,
              child: items.isEmpty
                  ? ListView(
                      children: const [
                        SizedBox(height: 120),
                        EmptyState(text: 'Тохирох бараа олдсонгүй', icon: Icons.search_off),
                      ],
                    )
                  : ItemGrid(
                      items: items,
                      onTap: (it) => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => ItemDetailScreen(item: it)),
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

enum SortType { none, priceAsc, priceDesc, discount }

class FilterState {
  final String query;
  final int? minPrice;
  final int? maxPrice;
  final Set<Wear> wears;
  final Set<ItemType> types;
  final Set<Rarity> rarities;
  final bool statTrakOnly;
  final bool stickersOnly;
  final bool bargainOnly;
  final SortType sort;

  const FilterState({
    this.query = '',
    this.minPrice,
    this.maxPrice,
    this.wears = const {},
    this.types = const {},
    this.rarities = const {},
    this.statTrakOnly = false,
    this.stickersOnly = false,
    this.bargainOnly = false,
    this.sort = SortType.none,
  });

  bool get isActive =>
      query.isNotEmpty ||
      minPrice != null ||
      maxPrice != null ||
      wears.isNotEmpty ||
      types.isNotEmpty ||
      rarities.isNotEmpty ||
      statTrakOnly ||
      stickersOnly ||
      bargainOnly ||
      sort != SortType.none;
}

class FilterDrawer extends StatefulWidget {
  final FilterState initial;
  final ValueChanged<FilterState> onApply;

  const FilterDrawer({super.key, required this.initial, required this.onApply});

  @override
  State<FilterDrawer> createState() => _FilterDrawerState();
}

class _FilterDrawerState extends State<FilterDrawer> {
  static const _sections = ['Хайх', 'Төрөл', 'Үнэ', 'Эрэмбэ', 'Элэгдэл', 'Зэрэглэл', 'Нэмэлт'];

  int _section = 0;
  late final TextEditingController _search;
  late final TextEditingController _min;
  late final TextEditingController _max;
  late Set<Wear> _wears;
  late Set<ItemType> _types;
  late Set<Rarity> _rarities;
  late bool _statTrak;
  late bool _stickers;
  late bool _bargain;
  late SortType _sort;

  @override
  void initState() {
    super.initState();
    final f = widget.initial;
    _search = TextEditingController(text: f.query);
    _min = TextEditingController(text: f.minPrice?.toString() ?? '');
    _max = TextEditingController(text: f.maxPrice?.toString() ?? '');
    _wears = {...f.wears};
    _types = {...f.types};
    _rarities = {...f.rarities};
    _statTrak = f.statTrakOnly;
    _stickers = f.stickersOnly;
    _bargain = f.bargainOnly;
    _sort = f.sort;
  }

  @override
  void dispose() {
    _search.dispose();
    _min.dispose();
    _max.dispose();
    super.dispose();
  }

  void _reset() {
    setState(() {
      _search.clear();
      _min.clear();
      _max.clear();
      _wears = {};
      _types = {};
      _rarities = {};
      _statTrak = false;
      _stickers = false;
      _bargain = false;
      _sort = SortType.none;
    });
  }

  void _apply() {
    widget.onApply(
      FilterState(
        query: _search.text.trim(),
        minPrice: int.tryParse(_min.text),
        maxPrice: int.tryParse(_max.text),
        wears: _wears,
        types: _types,
        rarities: _rarities,
        statTrakOnly: _statTrak,
        stickersOnly: _stickers,
        bargainOnly: _bargain,
        sort: _sort,
      ),
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width * 0.92;
    return Drawer(
      width: width,
      backgroundColor: KColors.bg,
      shape: const RoundedRectangleBorder(),
      child: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 20),
                          const KazekiLogo(size: 44, withText: true),
                          const SizedBox(height: 40),
                          Text(
                            _sections[_section],
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 16),
                          Expanded(child: _content()),
                        ],
                      ),
                    ),
                  ),
                  Container(
                    width: 110,
                    color: KColors.bgDark,
                    child: ListView.builder(
                      padding: const EdgeInsets.only(top: 120),
                      itemCount: _sections.length,
                      itemBuilder: (_, i) {
                        final active = i == _section;
                        return InkWell(
                          onTap: () => setState(() => _section = i),
                          child: Container(
                            height: 60,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              border: Border(
                                bottom: BorderSide(
                                  color: active ? KColors.green : KColors.divider,
                                  width: active ? 3 : 1,
                                ),
                              ),
                            ),
                            child: Text(
                              _sections[i],
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: active ? KColors.greenText : Colors.white,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: KColors.divider),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _reset,
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: KColors.green),
                        minimumSize: const Size.fromHeight(54),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      child: const Text(
                        'Цэвэрлэх',
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 17),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: FilledButton(
                      onPressed: _apply,
                      style: FilledButton.styleFrom(
                        backgroundColor: KColors.green,
                        minimumSize: const Size.fromHeight(54),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      child: const Text(
                        'Хэрэглэх',
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 17),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _check(String label, bool value, ValueChanged<bool> onChanged, {Widget? leading}) =>
      CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        activeColor: KColors.green,
        controlAffinity: ListTileControlAffinity.leading,
        secondary: leading,
        title: Text(label),
        value: value,
        onChanged: (v) => setState(() => onChanged(v ?? false)),
      );

  Widget _content() {
    switch (_sections[_section]) {
      case 'Хайх':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              decoration: BoxDecoration(
                color: KColors.field,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _search,
                      decoration: const InputDecoration(
                        hintText: 'Барааны нэр...',
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(horizontal: 16),
                      ),
                      onSubmitted: (_) => _apply(),
                    ),
                  ),
                  InkWell(
                    onTap: _apply,
                    child: Container(
                      width: 52,
                      height: 52,
                      decoration: const BoxDecoration(
                        color: KColors.green,
                        borderRadius: BorderRadius.horizontal(right: Radius.circular(16)),
                      ),
                      child: const Icon(Icons.search, color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => setState(_search.clear),
              style: FilledButton.styleFrom(backgroundColor: KColors.green),
              child: const Text('Арилгах', style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      case 'Төрөл':
        return ListView(
          children: [
            for (final t in ItemType.values)
              _check(
                t.label,
                _types.contains(t),
                (v) => v ? _types.add(t) : _types.remove(t),
                leading: Icon(t.icon, color: KColors.textGrey),
              ),
          ],
        );
      case 'Үнэ':
        return Column(
          children: [
            kInput(_min, 'Доод үнэ ₮', number: true),
            const SizedBox(height: 12),
            kInput(_max, 'Дээд үнэ ₮', number: true),
          ],
        );
      case 'Эрэмбэ':
        return Column(
          children: [
            _radio('Үндсэн', SortType.none),
            _radio('Үнэ өсөхөөр', SortType.priceAsc),
            _radio('Үнэ буурахаар', SortType.priceDesc),
            _radio('Хямдрал ихээр', SortType.discount),
          ],
        );
      case 'Элэгдэл':
        return ListView(
          children: [
            for (final w in Wear.values.where((w) => w != Wear.none))
              _check(
                '${w.short} · ${w.full}',
                _wears.contains(w),
                (v) => v ? _wears.add(w) : _wears.remove(w),
              ),
          ],
        );
      case 'Зэрэглэл':
        return ListView(
          children: [
            for (final r in Rarity.values)
              _check(
                r.label,
                _rarities.contains(r),
                (v) => v ? _rarities.add(r) : _rarities.remove(r),
                leading: CircleAvatar(radius: 8, backgroundColor: r.color),
              ),
          ],
        );
      default: // Нэмэлт
        return ListView(
          children: [
            _check('Зөвхөн StatTrak™', _statTrak, (v) => _statTrak = v),
            _check('Стикертэй', _stickers, (v) => _stickers = v),
            _check('Үнэ тохирох боломжтой', _bargain, (v) => _bargain = v),
          ],
        );
    }
  }

  Widget _radio(String label, SortType value) => RadioListTile<SortType>(
        contentPadding: EdgeInsets.zero,
        activeColor: KColors.green,
        title: Text(label),
        value: value,
        groupValue: _sort,
        onChanged: (v) => setState(() => _sort = v ?? SortType.none),
      );
}

// ============================================================
// Барааны дэлгэрэнгүй
// ============================================================

class ItemDetailScreen extends StatefulWidget {
  final Item item;
  const ItemDetailScreen({super.key, required this.item});

  @override
  State<ItemDetailScreen> createState() => _ItemDetailScreenState();
}

class _ItemDetailScreenState extends State<ItemDetailScreen> with AppAware<ItemDetailScreen> {
  late final List<double> _hist = priceHistory(widget.item);

  Item get item => widget.item;

  Future<void> _buy() async {
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    if (app.confirmBuy) {
      final yes = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: KColors.card,
          title: const Text('Худалдан авалт'),
          content: Text(
            '${item.name}\nҮнэ: ${formatMnt(item.price)}\nҮлдэгдэл: ${formatMnt(app.wallet)}',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Болих')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: KColors.green),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Авах', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      );
      if (yes != true) return;
    }
    final err = app.buy(item);
    if (err != null) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(err),
            action: SnackBarAction(
              label: 'Цэнэглэх',
              onPressed: () {
                if (mounted) showMoneyDialog(context, deposit: true);
              },
            ),
          ),
        );
      return;
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Амжилттай! Бараа агуулахад орлоо.')));
    nav.pop();
  }

  Future<void> _offer() async {
    final c = TextEditingController(text: '${(item.price * 0.9).round()}');
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    final price = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: KColors.card,
        title: const Text('Үнэ санал болгох'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Зарах үнэ: ${formatMnt(item.price)}', style: const TextStyle(color: KColors.textGrey)),
            const SizedBox(height: 12),
            TextField(
              controller: c,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(labelText: 'Таны санал', suffixText: '₮'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Болих')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: KColors.green),
            onPressed: () => Navigator.pop(ctx, int.tryParse(c.text)),
            child: const Text('Илгээх', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (price == null) return;
    final (ok, msg) = app.offer(item, price);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
    if (ok) nav.pop();
  }

  @override
  Widget build(BuildContext context) {
    final available = app.market.contains(item);
    final saved = app.saved.contains(item.id);
    final trendColor = item.changePercent <= 0 ? KColors.greenText : KColors.red;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: KColors.bgDark,
        centerTitle: true,
        title: const KazekiLogo(size: 40, withText: true),
        actions: [
          IconButton(
            tooltip: saved ? 'Хадгалснаас хасах' : 'Хадгалах',
            icon: Icon(saved ? Icons.bookmark : Icons.bookmark_border,
                color: saved ? KColors.greenText : Colors.white),
            onPressed: () {
              app.toggleSaved(item.id);
              toast(context, saved ? 'Хадгалснаас хасагдлаа' : 'Хадгалагдлаа');
            },
          ),
        ],
      ),
      body: Stack(
        children: [
          ListView(
            padding: const EdgeInsets.only(bottom: 180),
            children: [
              Container(
                height: 280,
                color: const Color(0xFF12141B),
                child: Stack(
                  children: [
                    Center(
                      child: Icon(item.icon, size: 170, color: Colors.white.withOpacity(0.9)),
                    ),
                    Positioned(
                      left: 12,
                      bottom: 8,
                      child: Row(
                        children: item.stickers
                            .map(
                              (_) => const Padding(
                                padding: EdgeInsets.only(right: 12),
                                child: Icon(Icons.shield, size: 36, color: KColors.gold),
                              ),
                            )
                            .toList(),
                      ),
                    ),
                  ],
                ),
              ),
              if (!available)
                Container(
                  color: KColors.red.withOpacity(0.15),
                  padding: const EdgeInsets.all(12),
                  child: const Text('Энэ бараа зарагдсан байна',
                      style: TextStyle(color: KColors.red)),
                ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(item.name,
                              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                          const SizedBox(height: 4),
                          Text(
                            item.subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: KColors.textGrey, fontSize: 16),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          formatMnt(item.price),
                          style: const TextStyle(
                            color: KColors.greenText,
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (item.changePercent != 0)
                          ChangeBadge(percent: item.changePercent, fontSize: 16),
                      ],
                    ),
                  ],
                ),
              ),
              _row('Төрөл:', item.type.label),
              _row('Зэрэглэл:', item.rarity.label, dotColor: item.rarityColor),
              if (app.showUsd && item.steamPrice > 0)
                _row('Steam үнэ:',
                    '\$${item.steamPrice.toStringAsFixed(2)} ≈ ${formatMnt(item.refPrice)}'),
              if (item.floatValue != null)
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Элэгдэл (float): ${item.floatValue}',
                          style: const TextStyle(color: KColors.textGrey, fontSize: 16)),
                      const SizedBox(height: 4),
                      WearBar(value: item.floatValue!, height: 10),
                    ],
                  ),
                ),
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: KColors.panel,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text('Үнийн түүх (14 хоног)',
                            style: TextStyle(fontWeight: FontWeight.w600)),
                        const Spacer(),
                        Text(
                          '${formatMnt(_hist.first)} → ${formatMnt(_hist.last)}',
                          style: TextStyle(color: trendColor, fontSize: 13),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 80,
                      width: double.infinity,
                      child: CustomPaint(painter: _SparkPainter(_hist, trendColor)),
                    ),
                  ],
                ),
              ),
              Container(
                margin: const EdgeInsets.symmetric(vertical: 8),
                padding: const EdgeInsets.all(12),
                color: KColors.panel,
                child: Row(
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: KColors.bgDark,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const KazekiLogo(size: 56),
                    ),
                    const SizedBox(width: 12),
                    _stat('Худалдагч', item.seller),
                    _stat('Хүргэлт/30 хоног', '93%'),
                    _stat('Хугацаа/30 хоног', '2 цаг'),
                  ],
                ),
              ),
              if (item.stickers.isNotEmpty) ...[
                const Padding(
                  padding: EdgeInsets.fromLTRB(12, 12, 12, 4),
                  child: Text('Наасан стикер', style: TextStyle(fontSize: 18)),
                ),
                ...item.stickers.map(
                  (s) => ListTile(
                    leading: const Icon(Icons.shield, color: KColors.gold, size: 30),
                    title: Text(s, style: const TextStyle(fontSize: 15)),
                    shape: const Border(bottom: BorderSide(color: KColors.divider)),
                  ),
                ),
              ],
            ],
          ),
          Positioned(
            left: 12,
            right: 12,
            bottom: 12,
            child: SafeArea(
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: KColors.bgDark,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: KColors.green, width: 1.5),
                  boxShadow: [
                    BoxShadow(color: KColors.green.withOpacity(0.25), blurRadius: 20),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _darkBtn(
                            'Захиалга өгөх',
                            () => showOrderSheet(
                              context,
                              name: item.name,
                              price: (item.price * 0.95).round(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _darkBtn(
                            item.bargain ? 'Үнэ санал болгох' : 'Тохиролцохгүй',
                            (available && item.bargain) ? _offer : null,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            children: [
                              Text(
                                formatMnt(item.price),
                                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                              ),
                              Text(
                                'Үлдэгдэл: ${formatMnt(app.wallet)}',
                                style: const TextStyle(color: KColors.textGrey, fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: FilledButton(
                            onPressed: available ? _buy : null,
                            style: FilledButton.styleFrom(
                              backgroundColor: KColors.green,
                              minimumSize: const Size.fromHeight(52),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            child: const Text(
                              'Авах',
                              style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _darkBtn(String label, VoidCallback? onTap) => TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(
          backgroundColor: KColors.panel,
          minimumSize: const Size.fromHeight(46),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: onTap == null ? KColors.textGrey : Colors.white, fontSize: 15),
        ),
      );

  Widget _stat(String label, String value) => Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: KColors.textGrey, fontSize: 12)),
            const SizedBox(height: 4),
            Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15)),
          ],
        ),
      );

  Widget _row(String label, String value, {Color? dotColor}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: KColors.divider)),
        ),
        child: Row(
          children: [
            Text(label, style: const TextStyle(color: KColors.textGrey, fontSize: 16)),
            const SizedBox(width: 12),
            Expanded(
              child: Text(value, textAlign: TextAlign.right, style: const TextStyle(fontSize: 16)),
            ),
            if (dotColor != null) ...[
              const SizedBox(width: 10),
              CircleAvatar(radius: 10, backgroundColor: dotColor),
            ],
          ],
        ),
      );
}

// ============================================================
// Агуулах
// ============================================================

class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key});

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> with AppAware<InventoryScreen> {
  int _tab = 0;
  bool _loading = false;

  Future<void> _refresh() async {
    setState(() => _loading = true);
    await Future.delayed(const Duration(milliseconds: 800));
    if (!mounted) return;
    setState(() => _loading = false);
    toast(context, 'Steam агуулах шинэчлэгдлээ');
  }

  Future<void> _openSell(Item item) async {
    final listed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => SellScreen(item: item)),
    );
    if (listed == true && mounted) setState(() => _tab = 1);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: KTopBar(
        tabs: ['Агуулах (${app.inventory.length})', 'Зарж буй (${app.listings.length})'],
        selected: _tab,
        onTap: (i) => setState(() => _tab = i),
        actions: const [GameSelector(), SizedBox(width: 8)],
      ),
      body: _tab == 0 ? _inventoryView() : _sellView(),
    );
  }

  Widget _inventoryView() {
    final items = app.inventory;
    return Column(
      children: [
        Container(
          color: KColors.panel,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              InkWell(
                onTap: _loading ? null : _refresh,
                child: Row(
                  children: [
                    _loading
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.sync, size: 26),
                    const SizedBox(width: 12),
                    const Text('Шинэчлэх', style: TextStyle(fontSize: 18)),
                  ],
                ),
              ),
              const Spacer(),
              Text('Нийт: ${items.length}',
                  style: const TextStyle(color: KColors.textGrey, fontSize: 16)),
            ],
          ),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: Text('Зарах барааныхаа дээр дарна уу',
              style: TextStyle(color: KColors.textGrey, fontSize: 13)),
        ),
        Expanded(
          child: items.isEmpty
              ? const EmptyState(text: 'Агуулах хоосон байна.\nЗах зээлээс бараа аваарай.')
              : ItemGrid(
                  items: items,
                  showPrice: false,
                  aspect: 0.9,
                  onTap: _openSell,
                ),
        ),
      ],
    );
  }

  Widget _sellView() {
    final items = app.listings;
    if (items.isEmpty) {
      return const EmptyState(text: 'Зарж буй бараа алга', icon: Icons.sell_outlined);
    }
    return ItemGrid(
      items: items,
      aspect: 0.75,
      badge: (_) => 'Худалдан авагч хайж байна…',
      onTap: _showListingActions,
    );
  }

  void _showListingActions(Item item) {
    final income = (item.price * (1 - feeRate)).floor();
    showModalBottomSheet(
      context: context,
      backgroundColor: KColors.card,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(item.icon, color: item.rarityColor),
              title: Text(item.name),
              subtitle: Text('Үнэ: ${formatMnt(item.price)} · Таны орлого: ${formatMnt(income)}'),
            ),
            if (item.refPrice > 0 && item.price > item.refPrice * 1.3)
              const ListTile(
                leading: Icon(Icons.warning_amber, color: KColors.orange),
                title: Text('Үнэ жишгээс хэт өндөр тул зарагдахгүй байж магадгүй'),
              ),
            ListTile(
              leading: const Icon(Icons.close, color: KColors.red),
              title: const Text('Зарахаа болих'),
              onTap: () {
                app.cancelListing(item);
                Navigator.pop(ctx);
                toast(context, 'Бараа агуулах руу буцлаа');
              },
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// Зарах дэлгэц
// ============================================================

class SellScreen extends StatefulWidget {
  final Item item;
  const SellScreen({super.key, required this.item});

  @override
  State<SellScreen> createState() => _SellScreenState();
}

class _SellScreenState extends State<SellScreen> {
  static const int minPrice = 100;

  final _buyer = TextEditingController();
  final _income = TextEditingController();
  bool _bargain = false;

  Item get item => widget.item;

  void _onBuyerChanged(String v) {
    final p = int.tryParse(v);
    _income.text = p == null ? '' : (p * (1 - feeRate)).floor().toString();
    setState(() {});
  }

  void _onIncomeChanged(String v) {
    final p = int.tryParse(v);
    _buyer.text = p == null ? '' : (p / (1 - feeRate)).ceil().toString();
    setState(() {});
  }

  void _useRef() {
    final p = math.max(minPrice, item.refPrice);
    _buyer.text = '$p';
    _onBuyerChanged(_buyer.text);
  }

  void _sell() {
    final price = int.tryParse(_buyer.text);
    if (price == null || price < minPrice) {
      toast(context, 'Хамгийн бага үнэ ${formatMnt(minPrice)}');
      return;
    }
    app.listItem(item, price, _bargain);
    toast(context, 'Зарахаар байршууллаа');
    Navigator.pop(context, true);
  }

  @override
  void dispose() {
    _buyer.dispose();
    _income.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final price = int.tryParse(_buyer.text) ?? 0;
    final tooHigh = item.refPrice > 0 && price > item.refPrice * 1.3;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: KColors.bgDark,
        centerTitle: true,
        title: const KazekiLogo(size: 40, withText: true),
      ),
      body: ListView(
        children: [
          Container(
            height: 240,
            color: const Color(0xFF12141B),
            child: Center(child: Icon(item.icon, size: 150, color: Colors.white70)),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.name, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                Text(item.subtitle, style: const TextStyle(color: KColors.textGrey, fontSize: 16)),
              ],
            ),
          ),
          _row('Зэрэглэл:', item.rarity.label, item.rarityColor),
          _row('Жишиг үнэ:', item.refPrice > 0 ? formatMnt(item.refPrice) : '--', null),
          if (item.paintSeed != null) _row('Хээний дугаар:', '${item.paintSeed}', null),
          if (item.floatValue != null)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Элэгдэл (float): ${item.floatValue}',
                      style: const TextStyle(color: KColors.textGrey, fontSize: 16)),
                  WearBar(value: item.floatValue!, height: 10),
                ],
              ),
            ),
          Container(
            margin: const EdgeInsets.only(top: 8),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            decoration: const BoxDecoration(
              color: KColors.bgDark,
              borderRadius: BorderRadius.vertical(top: Radius.circular(36)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 90,
                    height: 3,
                    color: KColors.green,
                    margin: const EdgeInsets.only(bottom: 20),
                  ),
                ),
                const Center(
                  child: Text('Зарах цэс', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                ),
                const SizedBox(height: 20),
                _field(_buyer, 'Худалдан авагч төлөх...', _onBuyerChanged),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 0, 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Хамгийн бага үнэ ${formatMnt(minPrice)} · Шимтгэл ${(feeRate * 100).round()}%',
                          style: const TextStyle(color: KColors.textGrey, fontSize: 14),
                        ),
                      ),
                      if (item.refPrice > 0)
                        TextButton(onPressed: _useRef, child: const Text('Жишиг үнээр')),
                    ],
                  ),
                ),
                _field(_income, 'Таны авах орлого...', _onIncomeChanged),
                if (tooHigh)
                  const Padding(
                    padding: EdgeInsets.only(top: 10),
                    child: Text(
                      'Үнэ жишгээс 30%-аас их өндөр тул зарагдахгүй байж магадгүй.',
                      style: TextStyle(color: KColors.orange),
                    ),
                  ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Checkbox(
                      value: _bargain,
                      activeColor: KColors.green,
                      side: const BorderSide(color: Colors.white54),
                      onChanged: (v) => setState(() => _bargain = v ?? false),
                    ),
                    const Expanded(
                      child: Text('Үнэ тохирохыг зөвшөөрөх', style: TextStyle(fontSize: 17)),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        onPressed: () => Navigator.pop(context),
                        style: TextButton.styleFrom(
                          backgroundColor: KColors.panel,
                          minimumSize: const Size.fromHeight(54),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        ),
                        child: const Text('Буцах', style: TextStyle(color: Colors.white, fontSize: 18)),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: FilledButton(
                        onPressed: _sell,
                        style: FilledButton.styleFrom(
                          backgroundColor: KColors.green,
                          minimumSize: const Size.fromHeight(54),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        ),
                        child: const Text('Зарах', style: TextStyle(color: Colors.white, fontSize: 18)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _field(TextEditingController c, String hint, ValueChanged<String> onChanged) => TextField(
        controller: c,
        onChanged: onChanged,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        style: const TextStyle(fontSize: 20),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(color: KColors.textGrey, fontSize: 18),
          suffixText: '₮',
          filled: true,
          fillColor: KColors.field,
          contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(18),
            borderSide: const BorderSide(color: KColors.divider),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(18),
            borderSide: const BorderSide(color: KColors.green),
          ),
        ),
      );

  Widget _row(String label, String value, Color? dot) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: KColors.divider)),
        ),
        child: Row(
          children: [
            Text(label, style: const TextStyle(color: KColors.textGrey, fontSize: 16)),
            const Spacer(),
            Text(value, style: const TextStyle(fontSize: 16)),
            if (dot != null) ...[
              const SizedBox(width: 10),
              CircleAvatar(radius: 10, backgroundColor: dot),
            ],
          ],
        ),
      );
}

// ============================================================
// Арилжаа
// ============================================================

class TradeScreen extends StatefulWidget {
  const TradeScreen({super.key});

  @override
  State<TradeScreen> createState() => _TradeScreenState();
}

class _TradeScreenState extends State<TradeScreen> with AppAware<TradeScreen> {
  int _tab = 0;
  bool? _asc; // null = огноогоор

  static const _kinds = [TradeKind.sell, TradeKind.buy, TradeKind.bargain];

  @override
  Widget build(BuildContext context) {
    int count(TradeKind k) => app.trades.where((t) => t.kind == k).length;
    final list = app.trades.where((t) => t.kind == _kinds[_tab]).toList();
    if (_asc == true) list.sort((a, b) => a.price.compareTo(b.price));
    if (_asc == false) list.sort((a, b) => b.price.compareTo(a.price));

    return Scaffold(
      appBar: KTopBar(
        tabs: [
          'Зарах (${count(TradeKind.sell)})',
          'Авах (${count(TradeKind.buy)})',
          'Тохиролцоо (${count(TradeKind.bargain)})',
        ],
        selected: _tab,
        onTap: (i) => setState(() => _tab = i),
        actions: [
          TextButton.icon(
            onPressed: () => setState(() => _asc = _asc == null ? true : (_asc! ? false : null)),
            icon: Text(
              'Үнэ',
              style: TextStyle(
                color: _asc == null ? Colors.white : KColors.greenText,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            label: Icon(
              _asc == null
                  ? Icons.unfold_more
                  : (_asc! ? Icons.arrow_drop_up : Icons.arrow_drop_down),
              color: Colors.white,
            ),
          ),
        ],
      ),
      body: list.isEmpty
          ? EmptyState(
              text: switch (_kinds[_tab]) {
                TradeKind.sell => 'Зарсан бараа алга.\nАгуулахаас бараа зараарай.',
                TradeKind.buy => 'Худалдаж авсан бараа алга.',
                TradeKind.bargain => 'Тохиролцоо хийгээгүй байна.\nБарааны дэлгэрэнгүйгээс үнэ санал болгоорой.',
              },
            )
          : ListView(
              padding: const EdgeInsets.all(12),
              children: list.map((t) => TradeTile(t)).toList(),
            ),
    );
  }
}

// ============================================================
// Авах захиалга
// ============================================================

class BuyOrderScreen extends StatefulWidget {
  const BuyOrderScreen({super.key});

  @override
  State<BuyOrderScreen> createState() => _BuyOrderScreenState();
}

class _BuyOrderScreenState extends State<BuyOrderScreen> with AppAware<BuyOrderScreen> {
  int _tab = 0;

  Future<void> _cancel(BuyOrder o) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: KColors.card,
        title: const Text('Захиалга цуцлах уу?'),
        content: Text('${o.name}\nБарьцаа ${formatMnt((o.qty - o.filled) * o.price)} дансанд буцаж орно.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Үгүй')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: KColors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Цуцлах', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (yes == true) app.cancelOrder(o);
  }

  Future<void> _quickSell(Item it) async {
    final p = app.instantPrice(it);
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: KColors.card,
        title: const Text('Шууд зарах уу?'),
        content: Text('${it.name}\n${formatMnt(p)} шууд дансанд орно.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Болих')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: KColors.green),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Зарах', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (yes == true) {
      app.quickSell(it);
      if (mounted) toast(context, '${formatMnt(p)} дансанд орлоо');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: KTopBar(
        tabs: ['Миний захиалга (${app.activeOrders})', 'Шууд зарах'],
        selected: _tab,
        onTap: (i) => setState(() => _tab = i),
      ),
      body: _tab == 1 ? _quickSellView() : (app.orders.isEmpty ? _emptyOrders() : _ordersView()),
    );
  }

  Widget _ordersView() {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Text('Барьцаалагдсан: ${formatMnt(app.frozen)}',
            style: const TextStyle(color: KColors.textGrey)),
        const SizedBox(height: 8),
        ...app.orders.map(
          (o) => Card(
            color: KColors.card,
            child: ListTile(
              title: Text(o.name, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 4),
                  Text('Нэгж: ${formatMnt(o.price)} · ${o.filled}/${o.qty} биелсэн',
                      style: const TextStyle(color: KColors.textGrey)),
                  const SizedBox(height: 6),
                  LinearProgressIndicator(
                    value: o.filled / o.qty,
                    color: KColors.green,
                    backgroundColor: KColors.divider,
                  ),
                  const SizedBox(height: 6),
                  StatusChip(o.statusLabel, o.statusColor),
                ],
              ),
              trailing: o.active
                  ? IconButton(
                      tooltip: 'Цуцлах',
                      icon: const Icon(Icons.close, color: KColors.red),
                      onPressed: () => _cancel(o),
                    )
                  : null,
            ),
          ),
        ),
        const SizedBox(height: 16),
        _placeBtn(),
      ],
    );
  }

  Widget _quickSellView() {
    final items = app.inventory;
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: KColors.greenDark.withOpacity(0.5),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Text(
            'Kazeki таны барааг жишиг үнийн 85%-иар шууд худалдан авна. Худалдан авагч хүлээх шаардлагагүй.',
            style: TextStyle(fontSize: 14),
          ),
        ),
        const SizedBox(height: 12),
        if (items.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 60),
            child: EmptyState(text: 'Агуулах хоосон байна'),
          ),
        ...items.map(
          (it) => Card(
            color: KColors.card,
            child: ListTile(
              leading: Icon(it.icon, color: it.rarityColor, size: 32),
              title: Text(it.name, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text(it.subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: KColors.textGrey)),
              trailing: FilledButton(
                style: FilledButton.styleFrom(backgroundColor: KColors.green),
                onPressed: () => _quickSell(it),
                child: Text(formatMnt(app.instantPrice(it)),
                    style: const TextStyle(color: Colors.white)),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _emptyOrders() => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: KColors.greenDark,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: const Icon(Icons.receipt_long, color: KColors.greenText, size: 38),
              ),
              const SizedBox(height: 24),
              const Text(
                'Танд захиалга алга',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              const Text(
                'Авахыг хүссэн бараагаа үнэтэй нь захиалаарай. Тохирох бараа гарвал автоматаар авна.',
                textAlign: TextAlign.center,
                style: TextStyle(color: KColors.textGrey, fontSize: 16),
              ),
              const SizedBox(height: 24),
              _placeBtn(),
            ],
          ),
        ),
      );

  Widget _placeBtn() => Center(
        child: FilledButton.icon(
          onPressed: () => showOrderSheet(context),
          style: FilledButton.styleFrom(
            backgroundColor: KColors.green,
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 18),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
            elevation: 8,
            shadowColor: KColors.green,
          ),
          icon: const Icon(Icons.add, color: Colors.white, size: 28),
          label: const Text(
            'Захиалга өгөх',
            style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w700),
          ),
        ),
      );
}

// ============================================================
// Профайл
// ============================================================

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  static void _go(BuildContext c, Widget w) {
    Navigator.push(c, MaterialPageRoute(builder: (_) => w));
  }

  Future<void> _logout(BuildContext context) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: KColors.card,
        title: const Text('Гарах уу?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Үгүй')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: KColors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Гарах', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (yes == true) app.logout();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final menu = <(IconData, String, VoidCallback)>[
          (Icons.notifications_none, 'Мэдэгдэл', () => _go(context, const MessagesScreen())),
          (Icons.person_outline, 'Хувийн мэдээлэл', () => _go(context, const PersonalInfoScreen())),
          (Icons.bookmark_border, 'Хадгалсан бараа', () => _go(context, const SavedScreen())),
          (Icons.access_time, 'Гүйлгээний түүх', () => _go(context, const TxnScreen())),
          (Icons.hourglass_empty, 'Арилжааны түүх', () => _go(context, const TradeHistoryScreen())),
          (Icons.settings_outlined, 'Тохиргоо', () => _go(context, const SettingsScreen())),
          (Icons.logout, 'Гарах', () => _logout(context)),
        ];

        return Scaffold(
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(14),
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: KColors.card,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: KColors.panel,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 80,
                              height: 80,
                              decoration: BoxDecoration(
                                color: KColors.bgDark,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: const KazekiLogo(size: 80),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                          decoration: BoxDecoration(
                                            color: KColors.bgDark,
                                            borderRadius: BorderRadius.circular(12),
                                          ),
                                          child: Row(
                                            children: [
                                              const Icon(Icons.bolt, color: KColors.greenText, size: 22),
                                              const SizedBox(width: 6),
                                              Text(
                                                '${app.points}',
                                                style: const TextStyle(
                                                  color: KColors.greenText,
                                                  fontSize: 20,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                        decoration: BoxDecoration(
                                          border: Border.all(color: KColors.textGrey),
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                        child: Text(
                                          'Түвшин ${app.level}',
                                          style: const TextStyle(
                                            color: KColors.textGrey,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 15,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      Expanded(child: _MiniStat('Арилжааны хувь', app.tradeRate)),
                                      Expanded(child: _MiniStat('Нийт арилжаа', '${app.doneTrades}')),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Container(
                            constraints: const BoxConstraints(maxWidth: 130),
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            decoration: BoxDecoration(
                              color: KColors.panel,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              app.username,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: InkWell(
                              onTap: () {
                                Clipboard.setData(ClipboardData(text: app.steamId));
                                toast(context, 'Steam ID хуулагдлаа');
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                decoration: BoxDecoration(
                                  color: KColors.panel,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  children: [
                                    const Text('Steam ID: ', style: TextStyle(color: KColors.textGrey)),
                                    Expanded(
                                      child: Text(
                                        app.steamId,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(color: KColors.greenText),
                                      ),
                                    ),
                                    const Icon(Icons.copy, size: 18),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        decoration: BoxDecoration(
                          color: KColors.panel,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: IntrinsicHeight(
                          child: Row(
                            children: [
                              Expanded(child: _Balance('Царцаасан', app.frozen, KColors.red)),
                              const VerticalDivider(color: KColors.textGrey),
                              Expanded(child: _Balance('Хүлээгдэж буй', app.pending, KColors.greenText)),
                              const VerticalDivider(color: KColors.textGrey),
                              Expanded(child: _Balance('Үлдэгдэл', app.wallet, Colors.white)),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(child: _bigBtn('Цэнэглэх', () => showMoneyDialog(context, deposit: true))),
                    const SizedBox(width: 10),
                    Expanded(child: _bigBtn('Татах', () => showMoneyDialog(context, deposit: false))),
                  ],
                ),
                const SizedBox(height: 12),
                ...menu.map(
                  (m) => Container(
                    decoration: const BoxDecoration(
                      border: Border(bottom: BorderSide(color: KColors.divider)),
                    ),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      leading: Icon(m.$1, size: 28, color: Colors.white),
                      title: Text(m.$2, style: const TextStyle(fontSize: 17)),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (m.$2 == 'Мэдэгдэл' && app.unread > 0)
                            StatusChip('${app.unread} шинэ', KColors.red),
                          const Icon(Icons.chevron_right, size: 28),
                        ],
                      ),
                      onTap: m.$3,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _bigBtn(String label, VoidCallback onTap) => TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(
          backgroundColor: KColors.bgDark,
          minimumSize: const Size.fromHeight(58),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        child: Text(
          label,
          style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800),
        ),
      );
}

class _MiniStat extends StatelessWidget {
  final String label;
  final String value;
  const _MiniStat(this.label, this.value);

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: KColors.textGrey, fontSize: 13)),
          Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        ],
      );
}

class _Balance extends StatelessWidget {
  final String label;
  final int value;
  final Color color;
  const _Balance(this.label, this.value, this.color);

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Text(label, textAlign: TextAlign.center, style: TextStyle(color: color, fontSize: 13)),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              formatMnt(value),
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      );
}

// ============================================================
// Профайлын дэд дэлгэцүүд
// ============================================================

AppBar _subBar(String title, {List<Widget>? actions}) => AppBar(
      backgroundColor: KColors.bgDark,
      title: Text(title),
      actions: actions,
    );

class MessagesScreen extends StatefulWidget {
  const MessagesScreen({super.key});

  @override
  State<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends State<MessagesScreen> with AppAware<MessagesScreen> {
  @override
  void initState() {
    super.initState();
    // Дэлгэц нээгдсэний дараа бүгдийг уншсан болгоно
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future.delayed(const Duration(seconds: 2), () => app.markAllRead());
    });
  }

  @override
  Widget build(BuildContext context) {
    final list = app.messages;
    return Scaffold(
      appBar: _subBar('Мэдэгдэл'),
      body: list.isEmpty
          ? const EmptyState(text: 'Мэдэгдэл алга', icon: Icons.notifications_off)
          : ListView(
              padding: const EdgeInsets.all(12),
              children: list
                  .map(
                    (m) => Card(
                      color: m.read ? KColors.card : KColors.greenDark.withOpacity(0.45),
                      child: ListTile(
                        leading: Icon(
                          m.read ? Icons.notifications_none : Icons.notifications_active,
                          color: m.read ? KColors.textGrey : KColors.greenText,
                        ),
                        title: Text(
                          m.title,
                          style: TextStyle(fontWeight: m.read ? FontWeight.w500 : FontWeight.w800),
                        ),
                        subtitle: Text(
                          '${m.body}\n${fmtDate(m.date)}',
                          style: const TextStyle(color: KColors.textGrey),
                        ),
                        isThreeLine: true,
                      ),
                    ),
                  )
                  .toList(),
            ),
    );
  }
}

class PersonalInfoScreen extends StatefulWidget {
  const PersonalInfoScreen({super.key});

  @override
  State<PersonalInfoScreen> createState() => _PersonalInfoScreenState();
}

class _PersonalInfoScreenState extends State<PersonalInfoScreen> {
  final _name = TextEditingController(text: app.username);
  final _email = TextEditingController(text: app.email);
  final _phone = TextEditingController(text: app.phone);

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _save() {
    final mail = _email.text.trim();
    if (mail.isNotEmpty && !mail.contains('@')) {
      toast(context, 'Имэйл хаяг буруу байна');
      return;
    }
    app.updateProfile(_name.text, mail, _phone.text);
    toast(context, 'Хадгалагдлаа');
    Navigator.pop(context);
  }

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 6, top: 14),
        child: Text(t, style: const TextStyle(color: KColors.textGrey)),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: _subBar('Хувийн мэдээлэл'),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _label('Хэрэглэгчийн нэр'),
          kInput(_name, 'Нэр'),
          _label('Имэйл'),
          kInput(_email, 'name@example.com'),
          _label('Утасны дугаар'),
          kInput(_phone, '8 оронтой дугаар', number: true),
          _label('Steam ID'),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: KColors.field,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(app.steamId, style: const TextStyle(color: KColors.textGrey)),
          ),
          const SizedBox(height: 28),
          FilledButton(
            onPressed: _save,
            style: FilledButton.styleFrom(
              backgroundColor: KColors.green,
              minimumSize: const Size.fromHeight(52),
            ),
            child: const Text('Хадгалах', style: TextStyle(color: Colors.white, fontSize: 17)),
          ),
        ],
      ),
    );
  }
}

class SavedScreen extends StatefulWidget {
  const SavedScreen({super.key});

  @override
  State<SavedScreen> createState() => _SavedScreenState();
}

class _SavedScreenState extends State<SavedScreen> with AppAware<SavedScreen> {
  @override
  Widget build(BuildContext context) {
    final items = app.market.where((m) => app.saved.contains(m.id)).toList();
    return Scaffold(
      appBar: _subBar('Хадгалсан бараа'),
      body: items.isEmpty
          ? const EmptyState(
              text: 'Хадгалсан бараа алга.\nБарааны дэлгэрэнгүйгээс хадгалах тэмдэг дарна.',
              icon: Icons.bookmark_border,
            )
          : ItemGrid(
              items: items,
              onTap: (it) => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => ItemDetailScreen(item: it)),
              ),
            ),
    );
  }
}

class TxnScreen extends StatefulWidget {
  const TxnScreen({super.key});

  @override
  State<TxnScreen> createState() => _TxnScreenState();
}

class _TxnScreenState extends State<TxnScreen> with AppAware<TxnScreen> {
  @override
  Widget build(BuildContext context) {
    final list = app.txns;
    return Scaffold(
      appBar: _subBar('Гүйлгээний түүх'),
      body: list.isEmpty
          ? const EmptyState(text: 'Гүйлгээ хийгдээгүй байна', icon: Icons.receipt_long)
          : ListView(
              padding: const EdgeInsets.all(12),
              children: list.map((t) {
                final plus = t.amount >= 0;
                final color = plus ? KColors.greenText : KColors.red;
                return Card(
                  color: KColors.card,
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: color.withOpacity(0.15),
                      child: Icon(plus ? Icons.south_west : Icons.north_east, color: color, size: 20),
                    ),
                    title: Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text(fmtDate(t.date), style: const TextStyle(color: KColors.textGrey)),
                    trailing: Text(
                      '${plus ? '+' : ''}${formatMnt(t.amount)}',
                      style: TextStyle(color: color, fontWeight: FontWeight.w700),
                    ),
                  ),
                );
              }).toList(),
            ),
    );
  }
}

class TradeHistoryScreen extends StatefulWidget {
  const TradeHistoryScreen({super.key});

  @override
  State<TradeHistoryScreen> createState() => _TradeHistoryScreenState();
}

class _TradeHistoryScreenState extends State<TradeHistoryScreen> with AppAware<TradeHistoryScreen> {
  @override
  Widget build(BuildContext context) {
    final list = app.trades;
    return Scaffold(
      appBar: _subBar('Арилжааны түүх'),
      body: list.isEmpty
          ? const EmptyState(text: 'Арилжаа хийгдээгүй байна', icon: Icons.hourglass_empty)
          : ListView(
              padding: const EdgeInsets.all(12),
              children: list.map((t) => TradeTile(t)).toList(),
            ),
    );
  }
}

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> with AppAware<SettingsScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: _subBar('Тохиргоо'),
      body: ListView(
        children: [
          SwitchListTile(
            activeColor: KColors.green,
            title: const Text('Мэдэгдэл авах'),
            subtitle: const Text('Худалдаа, захиалгын шинэ мэдэгдэл'),
            value: app.notify,
            onChanged: (v) => app.update(() => app.notify = v),
          ),
          SwitchListTile(
            activeColor: KColors.green,
            title: const Text('Steam үнийг (\$) харуулах'),
            value: app.showUsd,
            onChanged: (v) => app.update(() => app.showUsd = v),
          ),
          SwitchListTile(
            activeColor: KColors.green,
            title: const Text('Худалдан авахаас өмнө баталгаажуулах'),
            value: app.confirmBuy,
            onChanged: (v) => app.update(() => app.confirmBuy = v),
          ),
          const Divider(color: KColors.divider),
          const ListTile(title: Text('Хэл'), trailing: Text('Монгол')),
          const ListTile(title: Text('Валют'), trailing: Text('Төгрөг (₮)')),
          ListTile(
            title: const Text('Ханш'),
            trailing: Text('1\$ ≈ ${formatMnt(usdRate)}'),
          ),
          ListTile(
            title: const Text('Зарах шимтгэл'),
            trailing: Text('${(feeRate * 100).round()}%'),
          ),
          const ListTile(title: Text('Хувилбар'), trailing: Text('1.0.0')),
        ],
      ),
    );
  }
}
