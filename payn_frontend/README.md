# Payn Flutter Frontend

A modern Flutter application for the Payn payment platform with Material Design 3, smooth animations, and comprehensive transaction management.

## Features

### 🎨 Modern UI/UX
- **Material Design 3** with clean colors and smooth shadows
- **Automatic Light/Dark Mode** support
- **Responsive Layout** for mobile and tablet devices
- **Smooth Animations** for all interactions and transitions

### 🔐 Authentication
- **Login Screen** with animated form fields and validation
- **Signup Screen** with comprehensive form validation
- **Secure API Integration** with proper error handling

### 💰 Transaction Management
- **Dashboard** with incoming and outgoing transaction lists
- **Pay Screen** for sending payments with form validation
- **Approvals Screen** for managing pending transactions
- **Pull-to-Refresh** functionality with smooth animations

### 🎭 Animations & Polish
- **Hero Transitions** between screens
- **Card Elevation Animations** on tap
- **Fade and Slide Animations** for screen transitions
- **Ripple Effects** on buttons and interactive elements
- **Haptic Feedback** for better user experience

## Project Structure

```
lib/
├── main.dart                 # App entry point with theme configuration
├── models/
│   └── transaction.dart     # Transaction data model
├── screens/
│   ├── login_screen.dart    # Login with animations and validation
│   ├── signup_screen.dart   # Signup with form validation
│   ├── dashboard_screen.dart # Main dashboard with transaction lists
│   ├── pay_screen.dart      # Payment form with validation
│   └── approvals_screen.dart # Transaction approval management
├── services/
│   └── api_service.dart     # Backend API integration
├── widgets/
│   └── transaction_card.dart # Animated transaction card component
└── utils/
    └── app_theme.dart       # Material Design 3 theme configuration
```

## Getting Started

### Prerequisites
- Flutter SDK (3.9.2 or higher)
- Dart SDK
- Android Studio / VS Code with Flutter extensions

### Installation

1. **Clone the repository**
   ```bash
   git clone <repository-url>
   cd payn_frontend
   ```

2. **Install dependencies**
   ```bash
   flutter pub get
   ```

3. **Run the application**
   ```bash
   flutter run
   ```

## API Integration

The app integrates with the Payn backend API with the following endpoints:

- `POST /login` - User authentication
- `POST /signup` - User registration
- `GET /initialiseapp/:uid/:passhash` - Load dashboard data
- `POST /pay` - Create new payment
- `POST /approve/:tid` - Approve transaction

### API Service Features
- **Error Handling** with user-friendly messages
- **Loading States** with proper UI feedback
- **Network Error Recovery** with retry mechanisms
- **Response Validation** for data integrity

## Theme Configuration

The app uses a comprehensive Material Design 3 theme with:

### Light Theme
- Primary: Purple (#6750A4)
- Secondary: Gray (#625B71)
- Surface: White (#FFFBFE)
- Clean shadows and elevation

### Dark Theme
- Primary: Light Purple (#D0BCFF)
- Secondary: Light Gray (#CCC2DC)
- Surface: Dark Gray (#1C1B1F)
- Consistent with system preferences

## Screen Details

### Login Screen
- Animated form fields with fade-in effects
- Input validation with inline error messages
- Smooth transitions to dashboard
- Haptic feedback on interactions

### Signup Screen
- Comprehensive form validation
- Password confirmation with real-time validation
- Success feedback with navigation to login
- Animated header and form elements

### Dashboard Screen
- Transaction lists with pull-to-refresh
- Animated transaction cards
- Floating action buttons for quick actions
- Error handling with retry options

### Pay Screen
- Form validation for all fields
- Amount validation with number input
- Success feedback with haptic response
- Smooth navigation transitions

### Approvals Screen
- Pending transaction management
- Approval dialog with transaction details
- Animated list updates on approval
- Empty state with helpful messaging

## Animation Features

### Screen Transitions
- **Slide Transitions** between screens
- **Hero Animations** for shared elements
- **Fade Animations** for content loading

### Interactive Elements
- **Card Elevation** on tap with scale animation
- **Button Ripple Effects** for better feedback
- **Loading Animations** with smooth transitions

### List Animations
- **AnimatedSwitcher** for list item updates
- **Slide Animations** for new items
- **Fade Animations** for removed items

## Error Handling

The app includes comprehensive error handling:

- **Network Errors** with retry options
- **Validation Errors** with inline messages
- **API Errors** with user-friendly messages
- **Loading States** with proper UI feedback

## Performance Optimizations

- **Efficient State Management** with proper widget lifecycle
- **Animation Controllers** with proper disposal
- **Memory Management** for controllers and animations
- **Smooth 60fps Animations** with optimized rendering

## Dependencies

```yaml
dependencies:
  flutter:
    sdk: flutter
  cupertino_icons: ^1.0.8
  http: ^0.13.6

dev_dependencies:
  flutter_test:
    sdk: flutter
  flutter_lints: ^5.0.0
```

## Building for Production

### Android
```bash
flutter build apk --release
```

### iOS
```bash
flutter build ios --release
```

### Web
```bash
flutter build web --release
```

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Test thoroughly
5. Submit a pull request

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Support

For support and questions, please contact the development team or create an issue in the repository.