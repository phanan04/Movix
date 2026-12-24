import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:movix/core/cache/user_storage.dart';
import 'package:movix/core/models/movie_model.dart';

// Không khởi tạo Firebase trong test: chỉ kiểm tra phần dữ liệu trên máy.

WatchProgress progress(String slug, int seconds, DateTime at) => WatchProgress(
  movieSlug: slug,
  movieName: slug,
  posterUrl: '',
  episodeName: '1',
  episodeSlug: '1',
  positionSeconds: seconds,
  durationSeconds: 1000,
  updatedAt: at,
);

MovieItem movie(String slug) => MovieItem.fromJson({'slug': slug, 'name': slug});

String encodeMovies(List<String> slugs) => jsonEncode(slugs.map((s) => movie(s).toJson()).toList());

Future<SharedPreferences> start(Map<String, Object> values) async {
  SharedPreferences.setMockInitialValues(values);
  UserStorage().resetForTest();
  await UserStorage().init();
  return SharedPreferences.getInstance();
}

Future<void> signIn() => UserStorage().signInWithGoogle(
  id: 'uid1',
  name: 'A',
  email: 'a.b@gmail.com',
  avatarUrl: '',
);

List<String> myList() => UserStorage().myListNotifier.value.map((m) => m.slug).toList();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('xóa kho mật khẩu cũ lưu trên máy', () async {
    final prefs = await start({'app_registered_accounts': '{"a@b.com":{"password":"123456"}}'});
    expect(prefs.containsKey('app_registered_accounts'), isFalse);
  });

  test('không đăng nhập được khi không xác thực được qua Firebase', () async {
    await start({});
    await expectLater(
      UserStorage().loginAccount(email: 'a@b.com', password: '123456'),
      throwsA(isA<String>()),
    );
    expect(UserStorage().currentUserNotifier.value, isNull);
  });

  test('chuyển dữ liệu theo email sang dữ liệu theo ID', () async {
    final prefs = await start({'user_a_b_gmail_com_my_list': encodeMovies(['x'])});
    await signIn();
    expect(myList(), ['x']);
    expect(prefs.containsKey('u_uid1_my_list'), isTrue);
    expect(prefs.containsKey('user_a_b_gmail_com_my_list'), isFalse);
  });

  test('dữ liệu khách gộp vào tài khoản và không còn thấy sau khi đăng xuất', () async {
    await start({'guest_my_list': encodeMovies(['g'])});
    expect(myList(), ['g']);
    await signIn();
    expect(myList(), ['g']);
    await UserStorage().signOut();
    expect(myList(), isEmpty);
  });

  test('chế độ khách được nhớ', () async {
    await start({});
    expect(UserStorage().isGuestMode, isFalse);
    await UserStorage().enterAsGuest();
    expect(UserStorage().isGuestMode, isTrue);
  });

  test('gộp lịch sử giữ bản mới nhất của mỗi phim', () {
    final old = DateTime(2026, 1, 1);
    final recent = DateTime(2026, 2, 1);
    final result = UserStorage.mergeHistory(
      [progress('a', 10, recent), progress('b', 5, old)],
      [progress('a', 99, old)],
    );
    expect(result.map((h) => h.movieSlug), ['a', 'b']);
    expect(result.first.positionSeconds, 10);
  });

  test('gộp danh sách không lặp phim', () {
    final result = UserStorage.mergeMyList([movie('a'), movie('b')], [movie('a')]);
    expect(result.map((m) => m.slug), ['a', 'b']);
  });
}
