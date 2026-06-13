# Telekompass Mobile App

Telekompass is a Flutter mobile application for comparing mobile plans across different Turkish telecom operators. The app helps users find the best plan based on their data, minutes, and SMS needs.

## Features

- **Plan Comparison:** Compare plans from different operators
- **Advanced Filtering:** Filter plans by price, data, minutes, and SMS
- **Operator Information:** Browse details about various telecom operators
- **News & Campaigns:** Stay updated with latest operator news and campaigns
- **User Authentication:** Secure login and registration
- **Favorites:** Save favorite plans for quick access
- **Plan Sharing:** Share plans with others

## Project Structure

```
lib/
├── config/              # Configuration files (API, constants)
├── models/              # Data models
├── services/            # Business logic services
├── providers/           # Riverpod providers
├── screens/             # App screens/pages
├── widgets/             # Reusable widgets
├── theme/               # Theme and styling
├── utils/               # Helper functions and validators
├── routes/              # Navigation and routing
└── main.dart            # App entry point
```

## Tech Stack

- **Flutter:** Cross-platform mobile development
- **Riverpod:** State management
- **Dio:** HTTP client
- **Flutter Secure Storage:** Secure token storage
- **Material Design 3:** Modern UI design system

## Getting Started

### Prerequisites

- Flutter SDK 3.0+
- Dart 3.0+
- Android Studio or VS Code

### Installation

1. Clone the repository
```bash
git clone https://github.com/yourusername/telekompass_mobile.git
cd telekompass_mobile
```

2. Get dependencies
```bash
flutter pub get
```

3. Run the app
```bash
flutter run
```

## Development

### Code Structure

- **Models:** Define data structures in `lib/models/`
- **Services:** Implement business logic in `lib/services/`
- **Screens:** Create new screens in `lib/screens/`
- **Widgets:** Create reusable components in `lib/widgets/`

### State Management

This project uses **Riverpod** for state management:

- **Providers:** Define in `lib/providers/`
- **Services:** Extend `ChangeNotifier` for reactive updates

### Routing

Navigation is managed through `lib/routes/navigation.dart`:

```dart
AppNavigator.navigateTo(context, AppRoutes.plans);
```

### Styling

- Color scheme: `lib/theme/app_theme.dart`
- Text styles: `lib/theme/theme_data.dart`
- Custom widgets: `lib/widgets/`

## API Integration

The app communicates with a REST API:

- Base URL: Configured in `lib/config/api_config.dart`
- Client: `lib/services/api_service.dart`
- Authentication: Token-based (Bearer token)

### API Endpoints

- `POST /auth/register` - User registration
- `POST /auth/login` - User login
- `GET /operators` - List all operators
- `GET /plans` - List plans with filters
- `POST /plans/compare` - Compare plans
- `GET /news` - List news/campaigns

## Testing

Run tests:

```bash
flutter test
```

## Build for Release

### Android

```bash
flutter build apk
# or for app bundle
flutter build appbundle
```

### iOS

```bash
flutter build ios
```

## Contributing

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## Support

For support, email support@telekompass.com or open an issue on GitHub.

- [Lab: Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Cookbook: Useful Flutter samples](https://docs.flutter.dev/cookbook)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
