# Hướng dẫn điều hướng trang trong mobile

Tài liệu này mô tả cách điều hướng theo named routes hiện đang dùng trong dự án, bao gồm:
- Đăng ký route
- Điều hướng từ ListTile sang trang khác
- Các kiểu chuyển trang phổ biến
- Checklist debug khi không chuyển trang

## 1) Kiến trúc điều hướng hiện tại

Dự án đang dùng 3 thành phần chính:
- `AppRoutes`: nơi khai báo tất cả tên route
- `MaterialApp.routes`: nơi map route -> widget màn hình
- `AppNavigator`: helper dùng chung để push/replace/reset/goBack

## 2) Quy trình đầy đủ khi thêm một trang mới

### Bước 1: Tạo màn hình

Ví dụ tạo màn hình `FavorieItemsWidget` trong file:
- `lib/presentation/screens/favorite/favorite_items.dart`

### Bước 2: Thêm route constant

Thêm key route trong `lib/config/routes/app_routes.dart`:

```dart
static const String favorites = '/favorites';
```

### Bước 3: Đăng ký route trong MaterialApp

Trong `lib/main.dart`, import màn hình và đăng ký vào map `routes`:

```dart
import 'presentation/screens/favorite/favorite_items.dart';

routes: {
  AppRoutes.login: (_) => const LoginPage(),
  AppRoutes.home: (_) => const HomePageWidget(),
  AppRoutes.favorites: (_) => const FavorieItemsWidget(),
  AppRoutes.profile: (_) => const ProfilePageWidget(),
}
```

### Bước 4: Gọi điều hướng từ UI

Từ bất kỳ widget nào (button, ListTile...), gọi:

```dart
AppNavigator.goToNextPageNamed<void>(
  context,
  AppRoutes.favorites,
);
```

## 3) Điều hướng từ ListTile sang trang khác

Trong `lib/presentation/screens/favorite/favorite_tab.dart`, dùng `onTap` của `ListTile`:

```dart
ListTile(
  onTap: () {
    AppNavigator.goToNextPageNamed<void>(
      context,
      AppRoutes.favorites,
    );
  },
  title: Text('Yêu thích'),
)
```

Lưu ý:
- `ListTile` không có thuộc tính `navigateTo`.
- Thuộc tính đúng là `onTap`.

## 4) Các kiểu chuyển trang thường dùng

### Push sang trang mới

```dart
AppNavigator.goToNextPageNamed<void>(context, AppRoutes.profile);
```

### Replace trang hiện tại (không quay lại được trang cũ)

```dart
AppNavigator.replaceWithNamed<void>(context, AppRoutes.home);
```

### Reset cả stack về 1 trang

```dart
AppNavigator.resetToNamed<void>(context, AppRoutes.login);
```

### Quay lại trang trước

```dart
AppNavigator.goBack(context);
```

## 5) Truyền dữ liệu khi chuyển trang (arguments)

### Gửi arguments

```dart
AppNavigator.goToNextPageNamed<void>(
  context,
  AppRoutes.favorites,
  arguments: {
    'source': 'favorite_tab',
    'playlistId': 'fav_001',
  },
);
```

### Nhận arguments ở trang đích

```dart
final args = ModalRoute.of(context)?.settings.arguments;
final map = args is Map<String, dynamic> ? args : null;
final source = map?['source'] as String?;
```

## 6) Checklist debug khi bấm mà không chuyển trang

1. Đã có route constant trong `AppRoutes` chưa?
2. Đã đăng ký route trong `MaterialApp.routes` chưa?
3. Có import đúng màn hình trong `main.dart` chưa?
4. Đang gọi đúng key route chưa (`AppRoutes.favorites`...)?
5. Widget có dùng callback đúng không (`onTap`/`onPressed`)?
6. Có lỗi runtime do mismatch tab length hay không?
7. Chạy lại:

```bash
flutter analyze
```

## 7) Mẫu nhanh: từ FavoriteTab sang FavoriteItems

```dart
// app_routes.dart
static const String favorites = '/favorites';

// main.dart
AppRoutes.favorites: (_) => const FavorieItemsWidget(),

// favorite_tab.dart
onTap: () {
  AppNavigator.goToNextPageNamed<void>(context, AppRoutes.favorites);
}
```

---

Nếu bạn muốn, bước tiếp theo có thể bổ sung `onGenerateRoute` để typed arguments chặt chẽ hơn thay vì dùng Map.
