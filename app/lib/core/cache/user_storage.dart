import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/movie_model.dart';

class UserModel {
  final String id;
  final String name;
  final String email;
  final String avatarUrl;
  final String authProvider;
  final bool isVip;

  const UserModel({
    required this.id,
    required this.name,
    required this.email,
    required this.avatarUrl,
    required this.authProvider,
    this.isVip = true,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'email': email,
    'avatarUrl': avatarUrl,
    'authProvider': authProvider,
    'isVip': isVip,
  };

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Thành viên Movix',
      email: json['email']?.toString() ?? '',
      avatarUrl: json['avatarUrl']?.toString() ?? '',
      authProvider: json['authProvider']?.toString() ?? 'email',
      isVip: json['isVip'] == true,
    );
  }
}

class UserCommentItem {
  final String id;
  final String movieSlug;
  final String userName;
  final String userAvatar;
  final String content;
  final String timeText;
  int likes;
  bool isLiked;
  final String userId;
  final DateTime createdAt;

  UserCommentItem({
    required this.id,
    required this.movieSlug,
    required this.userName,
    required this.userAvatar,
    required this.content,
    required this.timeText,
    this.likes = 0,
    this.isLiked = false,
    this.userId = '',
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toJson() => {
    'id': id,
    'movieSlug': movieSlug,
    'userName': userName,
    'userAvatar': userAvatar,
    'content': content,
    'timeText': timeText,
    'likes': likes,
    'userId': userId,
    'createdAt': createdAt.toIso8601String(),
  };

  factory UserCommentItem.fromJson(Map<String, dynamic> json) {
    DateTime parsedDate;
    final rawDate = json['createdAt'];
    if (rawDate is Timestamp) {
      parsedDate = rawDate.toDate();
    } else if (rawDate is String) {
      parsedDate = DateTime.tryParse(rawDate) ?? DateTime.now();
    } else {
      parsedDate = DateTime.now();
    }

    return UserCommentItem(
      id: json['id']?.toString() ?? '',
      movieSlug: json['movieSlug']?.toString() ?? '',
      userName: json['userName']?.toString() ?? 'Người dùng',
      userAvatar: json['userAvatar']?.toString() ?? '',
      content: json['content']?.toString() ?? '',
      timeText: json['timeText']?.toString() ?? 'Vừa xong',
      likes: (json['likes'] as num?)?.toInt() ?? 0,
      isLiked: json['isLiked'] == true,
      userId: json['userId']?.toString() ?? '',
      createdAt: parsedDate,
    );
  }
}

class WatchProgress {
  final String movieSlug;
  final String movieName;
  final String posterUrl;
  final String episodeName;
  final String episodeSlug;
  final int positionSeconds;
  final int durationSeconds;
  final DateTime updatedAt;

  WatchProgress({
    required this.movieSlug,
    required this.movieName,
    required this.posterUrl,
    required this.episodeName,
    required this.episodeSlug,
    required this.positionSeconds,
    required this.durationSeconds,
    required this.updatedAt,
  });

  double get progressPercentage {
    if (durationSeconds <= 0) return 0.0;
    return (positionSeconds / durationSeconds).clamp(0.0, 1.0);
  }

  Map<String, dynamic> toJson() => {
    'movieSlug': movieSlug,
    'movieName': movieName,
    'posterUrl': posterUrl,
    'episodeName': episodeName,
    'episodeSlug': episodeSlug,
    'positionSeconds': positionSeconds,
    'durationSeconds': durationSeconds,
    'updatedAt': updatedAt.toIso8601String(),
  };

  factory WatchProgress.fromJson(Map<String, dynamic> json) {
    return WatchProgress(
      movieSlug: json['movieSlug']?.toString() ?? '',
      movieName: json['movieName']?.toString() ?? '',
      posterUrl: json['posterUrl']?.toString() ?? '',
      episodeName: json['episodeName']?.toString() ?? '',
      episodeSlug: json['episodeSlug']?.toString() ?? '',
      positionSeconds: (json['positionSeconds'] as num?)?.toInt() ?? 0,
      durationSeconds: (json['durationSeconds'] as num?)?.toInt() ?? 0,
      updatedAt: DateTime.tryParse(json['updatedAt']?.toString() ?? '') ?? DateTime.now(),
    );
  }
}

class UserStorage {
  static final UserStorage _instance = UserStorage._internal();
  factory UserStorage() => _instance;
  UserStorage._internal();

  SharedPreferences? _prefs;

  final ValueNotifier<UserModel?> currentUserNotifier = ValueNotifier(null);
  final ValueNotifier<List<MovieItem>> myListNotifier = ValueNotifier([]);
  final ValueNotifier<List<WatchProgress>> historyNotifier = ValueNotifier([]);
  final ValueNotifier<List<UserCommentItem>> commentsNotifier = ValueNotifier([]);

  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _cloudSyncSub;

  Future<void> init() async {
    _prefs ??= await SharedPreferences.getInstance();
    // Bản cũ lưu mật khẩu dạng chữ thường trên máy, xóa bỏ
    await _prefs!.remove('app_registered_accounts');
    _loadUser();
    await _verifySession();
    final user = currentUserNotifier.value;
    if (user != null) await _adoptLocalData(user);
    _loadMyList();
    _loadHistory();
    _loadComments();
    if (user != null) _startCloudSync(currentUserNotifier.value!.id);
  }

  @visibleForTesting
  void resetForTest() {
    _stopCloudSync();
    _prefs = null;
    currentUserNotifier.value = null;
    myListNotifier.value = [];
    historyNotifier.value = [];
  }

  /// Phiên đã lưu phải khớp với Firebase Auth. Tài khoản chỉ có trên máy (bản cũ)
  /// được chuyển thành khách, giữ nguyên danh sách và lịch sử.
  Future<void> _verifySession() async {
    final user = currentUserNotifier.value;
    if (user == null) return;
    User? firebaseUser;
    try {
      firebaseUser = await FirebaseAuth.instance.authStateChanges().first.timeout(const Duration(seconds: 5));
    } catch (e) {
      debugPrint('Không kiểm tra được phiên đăng nhập, giữ nguyên: $e');
      return;
    }
    if (firebaseUser == null) {
      await _moveData(from: _legacyPrefix(user), to: 'guest');
      currentUserNotifier.value = null;
      await _prefs!.remove('user_profile');
      await _prefs!.setBool('guest_mode', true);
    } else if (firebaseUser.uid != user.id) {
      final fixed = UserModel(
        id: firebaseUser.uid,
        name: user.name,
        email: user.email,
        avatarUrl: user.avatarUrl,
        authProvider: user.authProvider,
      );
      currentUserNotifier.value = fixed;
      await _prefs!.setString('user_profile', jsonEncode(fixed.toJson()));
    }
  }

  Future<SharedPreferences> _ensurePrefs() async {
    _prefs ??= await SharedPreferences.getInstance();
    return _prefs!;
  }

  // --- GUEST ---
  bool get isGuestMode => _prefs?.getBool('guest_mode') ?? false;

  Future<void> enterAsGuest() async {
    final p = await _ensurePrefs();
    await p.setBool('guest_mode', true);
    _loadMyList();
    _loadHistory();
  }

  // --- SCOPED STORAGE KEYS (Data Isolation per User) ---
  String _prefixFor(UserModel? user) => user == null ? 'guest' : 'u_${user.id}';

  /// Tiền tố theo email mà bản cũ đã dùng
  String _legacyPrefix(UserModel user) {
    final clean = (user.email.isNotEmpty ? user.email : user.id).toLowerCase().replaceAll(RegExp(r'[^a-z0-9_]'), '_');
    return 'user_$clean';
  }

  String _getMyListKey() => '${_prefixFor(currentUserNotifier.value)}_my_list';

  String _getHistoryKey() => '${_prefixFor(currentUserNotifier.value)}_history';

  List<T> _decodeList<T>(String key, T Function(Map<String, dynamic>) fromJson) {
    final raw = _prefs?.getString(key);
    if (raw == null) return <T>[];
    try {
      return (jsonDecode(raw) as List).map((e) => fromJson(Map<String, dynamic>.from(e as Map))).toList();
    } catch (e) {
      debugPrint('Error loading $key: $e');
      return <T>[];
    }
  }

  /// Gộp dữ liệu từ tiền tố [from] sang [to] rồi xóa bản cũ. Trả về true nếu có dữ liệu.
  Future<bool> _moveData({required String from, required String to}) async {
    final p = await _ensurePrefs();
    var moved = false;
    if (p.containsKey('${from}_my_list')) {
      final merged = mergeMyList(
        _decodeList('${from}_my_list', MovieItem.fromJson),
        _decodeList('${to}_my_list', MovieItem.fromJson),
      );
      await p.setString('${to}_my_list', jsonEncode(merged.map((e) => e.toJson()).toList()));
      await p.remove('${from}_my_list');
      moved = true;
    }
    if (p.containsKey('${from}_history')) {
      final merged = mergeHistory(
        _decodeList('${from}_history', WatchProgress.fromJson),
        _decodeList('${to}_history', WatchProgress.fromJson),
      );
      await p.setString('${to}_history', jsonEncode(merged.map((e) => e.toJson()).toList()));
      await p.remove('${from}_history');
      moved = true;
    }
    return moved;
  }

  /// Đưa dữ liệu kiểu cũ và dữ liệu lúc dùng khách vào tài khoản.
  Future<void> _adoptLocalData(UserModel user) async {
    final to = _prefixFor(user);
    var moved = await _moveData(from: _legacyPrefix(user), to: to);
    // Khóa 'user_my_list', 'user_history' của bản cũ hơn nữa
    moved = await _moveData(from: 'user', to: to) || moved;
    moved = await _moveData(from: 'guest', to: to) || moved;
    // Có dữ liệu mới gộp vào: lần đồng bộ tới phải hợp nhất, không để cloud ghi đè
    if (moved) await _prefs!.remove('synced_${user.id}');
  }

  // --- MERGE ---
  static List<MovieItem> mergeMyList(List<MovieItem> local, List<MovieItem> cloud) {
    final result = <MovieItem>[...cloud];
    for (final m in local) {
      final exists = result.any((r) => (m.tmdbId != null && r.tmdbId != null) ? r.tmdbId == m.tmdbId : r.slug == m.slug);
      if (!exists) result.add(m);
    }
    return result;
  }

  static List<WatchProgress> mergeHistory(List<WatchProgress> local, List<WatchProgress> cloud) {
    final map = <String, WatchProgress>{};
    for (final h in [...local, ...cloud]) {
      final old = map[h.movieSlug];
      if (old == null || h.updatedAt.isAfter(old.updatedAt)) map[h.movieSlug] = h;
    }
    final result = map.values.toList()..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return result.length > 50 ? result.sublist(0, 50) : result;
  }

  // --- CLOUD FIRESTORE SYNCHRONIZATION (Cross-Device Real-Time Sync) ---
  // Máy và cloud chỉ được hợp nhất một lần cho mỗi tài khoản (cờ 'synced_<uid>').
  // Sau đó cloud là chuẩn, nên mục đã xóa ở máy khác không sống lại. Thay đổi
  // lúc mất mạng do Firestore tự xếp hàng và gửi sau.
  bool _isSynced(String userId) => _prefs?.getBool('synced_$userId') ?? false;

  void _startCloudSync(String userId) {
    _cloudSyncSub?.cancel();
    _cloudSyncSub = null;
    if (userId.isEmpty) return;
    try {
      _cloudSyncSub = FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .snapshots(includeMetadataChanges: true)
          .listen((snapshot) {
        if (snapshot.metadata.hasPendingWrites) return;
        _applyCloudData(userId, snapshot.data(), isFromCache: snapshot.metadata.isFromCache);
      }, onError: (e) {
        debugPrint('Firestore real-time sync note: $e');
      });
    } catch (e) {
      debugPrint('Firestore sync initialization note: $e');
    }
  }

  void _stopCloudSync() {
    _cloudSyncSub?.cancel();
    _cloudSyncSub = null;
  }

  Future<void> refreshFromCloud() async {
    final user = currentUserNotifier.value;
    if (user == null) return;
    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.id)
          .get(const GetOptions(source: Source.server));
      _applyCloudData(user.id, doc.data(), isFromCache: false);
    } catch (e) {
      debugPrint('Firestore refresh note: $e');
    }
  }

  void _applyCloudData(String userId, Map<String, dynamic>? data, {required bool isFromCache}) {
    if (currentUserNotifier.value?.id != userId) return;
    final synced = _isSynced(userId);
    // Lần hợp nhất đầu phải dựa trên dữ liệu thật từ máy chủ
    if (!synced && isFromCache) return;
    try {
      if (data != null && data['myList'] is List) {
        var result = (data['myList'] as List)
            .map((e) => MovieItem.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
        if (!synced) result = mergeMyList(myListNotifier.value, result);
        myListNotifier.value = result;
        _prefs?.setString(_getMyListKey(), jsonEncode(result.map((e) => e.toJson()).toList()));
      }

      if (data != null && data['history'] is List) {
        final cloud = (data['history'] as List)
            .map((e) => WatchProgress.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
        final result = mergeHistory(synced ? const [] : historyNotifier.value, cloud);
        historyNotifier.value = result;
        _prefs?.setString(_getHistoryKey(), jsonEncode(result.map((e) => e.toJson()).toList()));
      }

      if (!synced) {
        _prefs?.setBool('synced_$userId', true);
        _pushAllToCloud(userId);
      }
    } catch (e) {
      debugPrint('Error applying cloud data: $e');
    }
  }

  Future<void> _pushMyListToCloud() async {
    final user = currentUserNotifier.value;
    // Chưa hợp nhất lần đầu thì chưa ghi, tránh đè dữ liệu trên cloud
    if (user == null || !_isSynced(user.id)) return;
    try {
      await FirebaseFirestore.instance.collection('users').doc(user.id).set({
        'myList': myListNotifier.value.map((e) => e.toJson()).toList(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('Error pushing myList to cloud: $e');
    }
  }

  Future<void> _pushHistoryToCloud() async {
    final user = currentUserNotifier.value;
    if (user == null || !_isSynced(user.id)) return;
    try {
      await FirebaseFirestore.instance.collection('users').doc(user.id).set({
        'history': historyNotifier.value.map((e) => e.toJson()).toList(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('Error pushing history to cloud: $e');
    }
  }

  Future<void> _pushAllToCloud(String userId) async {
    try {
      await FirebaseFirestore.instance.collection('users').doc(userId).set({
        'myList': myListNotifier.value.map((e) => e.toJson()).toList(),
        'history': historyNotifier.value.map((e) => e.toJson()).toList(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('Error pushing all data to cloud: $e');
    }
  }

  // --- AUTHENTICATION & REGISTRATION ---
  void _loadUser() {
    if (_prefs == null) return;
    final jsonStr = _prefs!.getString('user_profile');
    if (jsonStr != null) {
      try {
        currentUserNotifier.value = UserModel.fromJson(jsonDecode(jsonStr));
      } catch (e) {
        debugPrint('Error loading user profile: $e');
      }
    }
  }

  Future<void> _setActiveUser(UserModel user) async {
    final p = await _ensurePrefs();
    await _adoptLocalData(user);
    currentUserNotifier.value = user;
    await p.setString('user_profile', jsonEncode(user.toJson()));
    await p.setBool('guest_mode', false);
    _loadMyList();
    _loadHistory();
    _startCloudSync(user.id);
  }

  UserModel _fromFirebase(User u, {required String fallbackName}) => UserModel(
    id: u.uid,
    name: (u.displayName != null && u.displayName!.isNotEmpty) ? u.displayName! : fallbackName,
    email: u.email ?? '',
    avatarUrl: u.photoURL ?? '',
    authProvider: 'firebase_email',
  );

  String _authError(FirebaseAuthException e) {
    switch (e.code) {
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Email hoặc mật khẩu không đúng, hoặc tài khoản chưa tồn tại.';
      case 'email-already-in-use':
        return 'Email này đã được đăng ký. Vui lòng chuyển sang Đăng nhập!';
      case 'weak-password':
        return 'Mật khẩu quá yếu. Vui lòng đặt mật khẩu phức tạp hơn!';
      case 'invalid-email':
        return 'Định dạng email không hợp lệ!';
      case 'user-disabled':
        return 'Tài khoản này đã bị khóa.';
      case 'too-many-requests':
        return 'Bạn thử quá nhiều lần. Vui lòng đợi một lúc rồi thử lại.';
      case 'network-request-failed':
        return 'Không có kết nối mạng. Vui lòng thử lại.';
      default:
        return 'Không thể xác thực: ${e.message ?? e.code}';
    }
  }

  Future<UserModel> registerAccount({
    required String name,
    required String email,
    required String password,
  }) async {
    final trimmedEmail = email.trim().toLowerCase();
    final trimmedName = name.trim().isEmpty ? trimmedEmail.split('@')[0] : name.trim();

    if (!RegExp(r'^[\w.+-]+@([\w-]+\.)+[\w-]{2,}$').hasMatch(trimmedEmail)) {
      throw 'Định dạng email không hợp lệ. Vui lòng nhập đúng email (VD: abc@gmail.com)';
    }
    if (password.length < 6) {
      throw 'Mật khẩu phải có độ dài tối thiểu 6 ký tự!';
    }

    UserModel user;
    try {
      final cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: trimmedEmail,
        password: password,
      );
      await cred.user!.updateDisplayName(trimmedName);
      user = UserModel(
        id: cred.user!.uid,
        name: trimmedName,
        email: trimmedEmail,
        avatarUrl: '',
        authProvider: 'firebase_email',
      );
    } on FirebaseAuthException catch (e) {
      throw _authError(e);
    } catch (e) {
      debugPrint('Register error: $e');
      throw 'Không kết nối được máy chủ tài khoản. Vui lòng thử lại.';
    }
    await _setActiveUser(user);
    return user;
  }

  Future<UserModel> loginAccount({
    required String email,
    required String password,
  }) async {
    final trimmedEmail = email.trim().toLowerCase();
    if (trimmedEmail.isEmpty || password.isEmpty) {
      throw 'Vui lòng nhập đầy đủ Email và Mật khẩu!';
    }

    UserModel user;
    try {
      final cred = await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: trimmedEmail,
        password: password,
      );
      user = _fromFirebase(cred.user!, fallbackName: trimmedEmail.split('@')[0]);
    } on FirebaseAuthException catch (e) {
      throw _authError(e);
    } catch (e) {
      debugPrint('Login error: $e');
      throw 'Không kết nối được máy chủ tài khoản. Vui lòng thử lại.';
    }
    await _setActiveUser(user);
    return user;
  }

  /// Ghi nhận phiên Google. [id] phải là UID do Firebase Auth cấp.
  Future<void> signInWithGoogle({
    required String id,
    required String name,
    required String email,
    required String avatarUrl,
  }) async {
    final cleanEmail = email.toLowerCase().trim();
    await _setActiveUser(UserModel(
      id: id,
      name: name.isNotEmpty ? name : cleanEmail.split('@')[0],
      email: cleanEmail,
      avatarUrl: avatarUrl,
      authProvider: 'google',
    ));
  }

  Future<void> signOut() async {
    _stopCloudSync();
    try {
      await FirebaseAuth.instance.signOut();
    } catch (_) {}
    currentUserNotifier.value = null;
    await _prefs?.remove('user_profile');
    await _prefs?.setBool('guest_mode', false);
    _loadMyList();
    _loadHistory();
  }

  /// Email là định danh đăng nhập nên không đổi ở đây.
  Future<void> updateProfile({required String name, String? avatarUrl}) async {
    final current = currentUserNotifier.value;
    if (current == null) return;
    final user = UserModel(
      id: current.id,
      name: name,
      email: current.email,
      avatarUrl: avatarUrl ?? current.avatarUrl,
      authProvider: current.authProvider,
    );
    currentUserNotifier.value = user;
    await _prefs?.setString('user_profile', jsonEncode(user.toJson()));
    try {
      final firebaseUser = FirebaseAuth.instance.currentUser;
      await firebaseUser?.updateDisplayName(user.name);
      if (user.avatarUrl.isNotEmpty) await firebaseUser?.updatePhotoURL(user.avatarUrl);
    } catch (e) {
      debugPrint('Firebase updateProfile note: $e');
    }
  }

  Future<void> changePassword({
    required String oldPassword,
    required String newPassword,
  }) async {
    final user = currentUserNotifier.value;
    if (user == null) throw 'Vui lòng đăng nhập để đổi mật khẩu!';
    if (user.authProvider == 'google') {
      throw 'Tài khoản đăng nhập bằng Google không sử dụng mật khẩu riêng.';
    }
    if (newPassword.length < 6) throw 'Mật khẩu mới phải có tối thiểu 6 ký tự!';

    try {
      final firebaseUser = FirebaseAuth.instance.currentUser;
      if (firebaseUser == null) throw 'Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.';
      await firebaseUser.reauthenticateWithCredential(
        EmailAuthProvider.credential(email: user.email, password: oldPassword),
      );
      await firebaseUser.updatePassword(newPassword);
    } on FirebaseAuthException catch (e) {
      if (e.code == 'wrong-password' || e.code == 'invalid-credential') {
        throw 'Mật khẩu hiện tại không chính xác!';
      }
      throw _authError(e);
    }
  }

  Future<void> clearWatchHistory() async {
    historyNotifier.value = [];
    final key = _getHistoryKey();
    await _prefs?.remove(key);
    _pushHistoryToCloud();
  }

  Future<void> clearMyList() async {
    myListNotifier.value = [];
    final key = _getMyListKey();
    await _prefs?.remove(key);
    _pushMyListToCloud();
  }

  // --- MY LIST (Favorites - Per Account Scoped) ---
  void _loadMyList() {
    myListNotifier.value = _decodeList(_getMyListKey(), MovieItem.fromJson);
  }

  bool _isSameMovie(MovieItem a, String slug, int? tmdbId) {
    if (tmdbId != null && a.tmdbId != null) {
      return a.tmdbId == tmdbId;
    }
    return a.slug == slug;
  }

  bool isInMyList(String slug, {int? tmdbId}) {
    return myListNotifier.value.any((m) => _isSameMovie(m, slug, tmdbId));
  }

  Future<void> toggleMyList(MovieItem movie) async {
    HapticFeedback.selectionClick();
    final current = List<MovieItem>.from(myListNotifier.value);
    final idx = current.indexWhere((m) => _isSameMovie(m, movie.slug, movie.tmdbId));
    if (idx >= 0) {
      current.removeAt(idx);
    } else {
      current.insert(0, movie);
    }
    myListNotifier.value = current;
    final key = _getMyListKey();
    await _prefs?.setString(key, jsonEncode(current.map((e) => e.toJson()).toList()));
    _pushMyListToCloud();
  }

  Future<void> removeMyListItem(MovieItem movie) async {
    await removeMyListItems([movie]);
  }

  Future<void> removeMyListItems(List<MovieItem> movies) async {
    if (movies.isEmpty) return;
    final current = List<MovieItem>.from(myListNotifier.value);
    current.removeWhere((item) => movies.any((m) => _isSameMovie(item, m.slug, m.tmdbId)));
    myListNotifier.value = current;
    final key = _getMyListKey();
    await _prefs?.setString(key, jsonEncode(current.map((e) => e.toJson()).toList()));
    _pushMyListToCloud();
  }

  // --- WATCH HISTORY & RESUME (Per Account Scoped) ---
  void _loadHistory() {
    historyNotifier.value = _decodeList(_getHistoryKey(), WatchProgress.fromJson);
  }

  WatchProgress? getProgress(String movieSlug) {
    return historyNotifier.value.cast<WatchProgress?>().firstWhere(
      (h) => h?.movieSlug == movieSlug,
      orElse: () => null,
    );
  }

  Future<void> saveProgress(WatchProgress progress) async {
    final current = List<WatchProgress>.from(historyNotifier.value);
    current.removeWhere((h) => h.movieSlug == progress.movieSlug);
    current.insert(0, progress);
    if (current.length > 50) current.removeLast();

    historyNotifier.value = current;
    final key = _getHistoryKey();
    await _prefs?.setString(key, jsonEncode(current.map((e) => e.toJson()).toList()));
    _pushHistoryToCloud();
  }

  Future<void> removeHistoryItem(String movieSlug) async {
    await removeHistoryItems([movieSlug]);
  }

  Future<void> removeHistoryItems(List<String> movieSlugs) async {
    if (movieSlugs.isEmpty) return;
    final slugSet = movieSlugs.toSet();
    final current = List<WatchProgress>.from(historyNotifier.value);
    current.removeWhere((h) => slugSet.contains(h.movieSlug));

    historyNotifier.value = current;
    final key = _getHistoryKey();
    await _prefs?.setString(key, jsonEncode(current.map((e) => e.toJson()).toList()));
    _pushHistoryToCloud();
  }

  // --- REAL COMMENTS PERSISTENCE ---
  void _loadComments() {
    if (_prefs == null) return;
    final jsonStr = _prefs!.getString('user_comments');
    if (jsonStr != null) {
      try {
        final list = jsonDecode(jsonStr) as List;
        commentsNotifier.value = list.map((e) => UserCommentItem.fromJson(e)).toList();
      } catch (e) {
        debugPrint('Error loading comments: $e');
      }
    }
  }

  List<UserCommentItem> getCommentsForMovie(String movieSlug) {
    return commentsNotifier.value.where((c) => c.movieSlug == movieSlug).toList();
  }

  Stream<List<UserCommentItem>> streamCommentsForMovie(String movieSlug) {
    return FirebaseFirestore.instance
        .collection('comments')
        .where('movieSlug', isEqualTo: movieSlug)
        .snapshots()
        .map((snapshot) {
          final currentUserId = currentUserNotifier.value?.id ?? '';
          final list = snapshot.docs.map((doc) {
            final data = Map<String, dynamic>.from(doc.data());
            data['id'] = doc.id;
            final likedBy = List<String>.from(data['likedBy'] ?? []);
            data['isLiked'] = currentUserId.isNotEmpty && likedBy.contains(currentUserId);
            return UserCommentItem.fromJson(data);
          }).toList();
          list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
          return list;
        });
  }

  Future<void> addComment({
    required String movieSlug,
    required String content,
  }) async {
    final user = currentUserNotifier.value;
    final commentId = 'cmt_${DateTime.now().millisecondsSinceEpoch}';
    final now = DateTime.now();

    final newComment = UserCommentItem(
      id: commentId,
      movieSlug: movieSlug,
      userName: user != null && user.name.isNotEmpty ? user.name : 'Khán giả Movix',
      userAvatar: user != null ? user.avatarUrl : '',
      content: content,
      timeText: 'Vừa xong',
      likes: 0,
      userId: user?.id ?? '',
      createdAt: now,
    );

    // 1. Lưu cục bộ trước (offline-first)
    final current = List<UserCommentItem>.from(commentsNotifier.value);
    current.insert(0, newComment);
    commentsNotifier.value = current;
    await _prefs?.setString('user_comments', jsonEncode(current.map((e) => e.toJson()).toList()));

    // 2. Đồng bộ lên Cloud Firestore
    try {
      await FirebaseFirestore.instance.collection('comments').doc(commentId).set({
        'id': commentId,
        'movieSlug': movieSlug,
        'userName': newComment.userName,
        'userAvatar': newComment.userAvatar,
        'content': content,
        'timeText': newComment.timeText,
        'likes': 0,
        'likedBy': [],
        'userId': newComment.userId,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('Cloud addComment note: $e');
    }
  }

  Future<void> toggleLikeComment(String commentId) async {
    final user = currentUserNotifier.value;
    final userId = user?.id ?? 'guest_${_prefs?.getString('guest_id') ?? 'anon'}';
    try {
      final docRef = FirebaseFirestore.instance.collection('comments').doc(commentId);
      final doc = await docRef.get();
      if (doc.exists && doc.data() != null) {
        final data = doc.data()!;
        final likedBy = List<String>.from(data['likedBy'] ?? []);
        if (likedBy.contains(userId)) {
          likedBy.remove(userId);
        } else {
          likedBy.add(userId);
        }
        await docRef.update({
          'likes': likedBy.length,
          'likedBy': likedBy,
        });
      }
    } catch (e) {
      debugPrint('Cloud toggleLikeComment note: $e');
    }
  }

  /// Gửi email khôi phục mật khẩu thông qua Firebase Authentication
  Future<void> sendPasswordResetEmail(String email) async {
    final cleanEmail = email.trim().toLowerCase();
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: cleanEmail);
    } on FirebaseAuthException catch (e) {
      if (e.code == 'user-not-found') {
        throw 'Email này chưa được đăng ký tài khoản trên hệ thống Movix!';
      } else if (e.code == 'invalid-email') {
        throw 'Định dạng email không hợp lệ!';
      }
      throw 'Không thể gửi email khôi phục: ${e.message}';
    } catch (e) {
      throw 'Lỗi kết nối Firebase: $e';
    }
  }
}
