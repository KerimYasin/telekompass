/// E-posta formatı doğrulama
String? validateEmail(String? value) {
  if (value == null || value.isEmpty) {
    return 'E-posta adresi gereklidir';
  }
  final emailRegex = RegExp(
    r'^[a-zA-Z0-9._%+\-]+@[a-zA-Z0-9.\-]+\.[a-zA-Z]{2,}$',
  );
  if (!emailRegex.hasMatch(value.trim())) {
    return 'Geçerli bir e-posta adresi girin';
  }
  return null;
}

/// Şifre doğrulama
String? validatePassword(String? value) {
  if (value == null || value.isEmpty) {
    return 'Şifre gereklidir';
  }
  if (value.length < 8) {
    return 'Şifre en az 8 karakter olmalıdır';
  }
  if (!value.contains(RegExp(r'[A-Z]'))) {
    return 'Şifre en az bir büyük harf içermelidir';
  }
  if (!value.contains(RegExp(r'[a-z]'))) {
    return 'Şifre en az bir küçük harf içermelidir';
  }
  if (!value.contains(RegExp(r'[0-9]'))) {
    return 'Şifre en az bir rakam içermelidir';
  }
  return null;
}

/// Şifre onaylama doğrulama
String? validatePasswordConfirmation(String? value, String? password) {
  if (value == null || value.isEmpty) {
    return 'Şifreyi onaylamanız gereklidir';
  }
  if (value != password) {
    return 'Şifreler eşleşmiyor';
  }
  return null;
}

/// Ad soyad doğrulama
String? validateName(String? value) {
  if (value == null || value.isEmpty) {
    return 'Ad soyad gereklidir';
  }
  if (value.trim().length < 2) {
    return 'Ad soyad en az 2 karakter olmalıdır';
  }
  if (value.trim().length > 50) {
    return 'Ad soyad en fazla 50 karakter olabilir';
  }
  return null;
}

/// Telefon numarası doğrulama (Türk formatı)
String? validatePhoneNumber(String? value) {
  if (value == null || value.isEmpty) {
    return 'Telefon numarası gereklidir';
  }
  final digits = value.replaceAll(RegExp(r'[^0-9]'), '');
  final phoneRegex = RegExp(r'^[0-9]{10}$|^5[0-9]{9}$');
  if (!phoneRegex.hasMatch(digits)) {
    return 'Geçerli bir Türk telefon numarası girin';
  }
  return null;
}

/// Fiyat doğrulama
String? validatePrice(String? value) {
  if (value == null || value.isEmpty) {
    return 'Fiyat gereklidir';
  }
  final price = double.tryParse(value);
  if (price == null) {
    return 'Geçerli bir fiyat girin';
  }
  if (price < 0) {
    return 'Fiyat negatif olamaz';
  }
  return null;
}

/// Veri (GB) doğrulama
String? validateData(String? value) {
  if (value == null || value.isEmpty) {
    return 'Veri miktarı gereklidir';
  }
  final data = double.tryParse(value);
  if (data == null) {
    return 'Geçerli bir veri miktarı girin';
  }
  if (data < 0) {
    return 'Veri miktarı negatif olamaz';
  }
  return null;
}

/// Dakika doğrulama
String? validateMinutes(String? value) {
  if (value == null || value.isEmpty) {
    return 'Dakika gereklidir';
  }
  final minutes = int.tryParse(value);
  if (minutes == null) {
    return 'Geçerli bir sayı girin';
  }
  if (minutes < 0) {
    return 'Dakika negatif olamaz';
  }
  return null;
}

/// Şifre gücünü 0–4 arası döner (ProgressIndicator için)
int passwordStrengthScore(String password) {
  if (password.isEmpty) return 0;
  int score = 0;
  if (password.length >= 8) score++;
  if (password.contains(RegExp(r'[A-Z]'))) score++;
  if (password.contains(RegExp(r'[a-z]'))) score++;
  if (password.contains(RegExp(r'[0-9]'))) score++;
  if (password.contains(RegExp(r'[!@#\$%^&*(),.?":{}|<>]'))) score++;
  return score.clamp(0, 4);
}
