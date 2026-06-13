import 'dart:convert';



import 'package:flutter/foundation.dart';

import 'package:google_sign_in/google_sign_in.dart';

import 'package:sign_in_with_apple/sign_in_with_apple.dart';



import '../config/auth_config.dart';



class SocialAuthCredentials {

  final String? idToken;

  final String? accessToken;

  final String? email;

  final String? fullName;

  final String? avatarUrl;



  const SocialAuthCredentials({

    this.idToken,

    this.accessToken,

    this.email,

    this.fullName,

    this.avatarUrl,

  });



  bool get hasToken =>

      (idToken != null && idToken!.isNotEmpty) ||

      (accessToken != null && accessToken!.isNotEmpty);

}



/// Google ve Apple native / web giriş akışlarını yönetir.

class SocialAuthService {

  GoogleSignIn? _googleSignIn;



  GoogleSignIn get _google {

    _googleSignIn ??= GoogleSignIn(

      clientId: kIsWeb && AuthConfig.isGoogleConfigured

          ? AuthConfig.googleWebClientId

          : null,

      scopes: const ['openid', 'email', 'profile'],

    );

    return _googleSignIn!;

  }



  static Map<String, dynamic> _decodeJwtPayload(String token) {

    try {

      final parts = token.split('.');

      if (parts.length != 3) {

        return {};

      }

      final normalized = base64Url.normalize(parts[1]);

      return json.decode(utf8.decode(base64Url.decode(normalized)))

          as Map<String, dynamic>;

    } catch (_) {

      return {};

    }

  }



  Future<SocialAuthCredentials?> signInWithGoogle() async {

    if (!AuthConfig.isGoogleConfigured && kIsWeb) {

      throw StateError(

        'Google girişi yapılandırılmamış. '

        'GOOGLE_WEB_CLIENT_ID değerini .env dosyasına ekleyin.',

      );

    }



    final account = await _google.signIn();

    if (account == null) {

      return null;

    }



    final auth = await account.authentication;

    final idToken = auth.idToken;

    final accessToken = auth.accessToken;



    if ((idToken == null || idToken.isEmpty) &&

        (accessToken == null || accessToken.isEmpty)) {

      throw StateError(

        'Google oturum jetonu alınamadı. '

        'web/index.html içindeki google-signin-client_id meta etiketini kontrol edin.',

      );

    }



    final claims =

        idToken != null && idToken.isNotEmpty ? _decodeJwtPayload(idToken) : {};

    final email = (claims['email'] as String?) ?? account.email;

    final fullName = (claims['name'] as String?) ??

        (claims['given_name'] as String?) ??

        account.displayName;



    return SocialAuthCredentials(

      idToken: idToken,

      accessToken: accessToken,

      email: email,

      fullName: fullName,

      avatarUrl: account.photoUrl,

    );

  }



  Future<SocialAuthCredentials?> signInWithApple() async {

    final isNativeApplePlatform =

        defaultTargetPlatform == TargetPlatform.iOS ||

            defaultTargetPlatform == TargetPlatform.macOS;



    if (kIsWeb && !AuthConfig.isAppleConfigured) {

      throw StateError(

        'Apple girişi yapılandırılmamış. '

        'APPLE_SERVICE_ID ve APPLE_REDIRECT_URI dart-define değerlerini ekleyin.',

      );

    }



    if (!kIsWeb && !isNativeApplePlatform) {

      throw StateError('Apple girişi yalnızca iOS, macOS ve Web üzerinde desteklenir.');

    }



    final credential = await SignInWithApple.getAppleIDCredential(

      scopes: const [

        AppleIDAuthorizationScopes.email,

        AppleIDAuthorizationScopes.fullName,

      ],

      webAuthenticationOptions: kIsWeb && AuthConfig.isAppleConfigured

          ? WebAuthenticationOptions(

              clientId: AuthConfig.appleServiceId,

              redirectUri: Uri.parse(AuthConfig.appleRedirectUri),

            )

          : null,

    );



    final idToken = credential.identityToken;

    if (idToken == null || idToken.isEmpty) {

      throw StateError('Apple oturum jetonu alınamadı.');

    }



    final given = credential.givenName?.trim();

    final family = credential.familyName?.trim();

    final fullName = [given, family]

        .whereType<String>()

        .where((part) => part.isNotEmpty)

        .join(' ')

        .trim();



    return SocialAuthCredentials(

      idToken: idToken,

      email: credential.email,

      fullName: fullName.isEmpty ? null : fullName,

    );

  }



  Future<void> signOutGoogle() async {

    if (_googleSignIn != null) {

      await _googleSignIn!.signOut();

    }

  }

}


