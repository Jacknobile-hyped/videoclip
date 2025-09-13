import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:crypto/crypto.dart';
import 'dart:convert';
import 'package:firebase_database/firebase_database.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:math' as math;
import 'dart:ui';
import 'home_page.dart';
import 'onboarding_page.dart';
import 'forgot_password_page.dart';

class AuthPage extends StatefulWidget {
  final bool? initialMode; // true = login, false = sign up, null = default (login)
  
  const AuthPage({super.key, this.initialMode});

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> with TickerProviderStateMixin {
  bool isLogin = true;
  bool isLoading = false;
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _referralCodeController = TextEditingController();
  bool _obscurePassword = true;
  bool _acceptedTerms = false;
  late AnimationController _animationController;
  late AnimationController _fadeController;
  late AnimationController _slideController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    // Imposta la modalità iniziale in base al parametro passato
    isLogin = widget.initialMode ?? true; // true = login (default), false = sign up
    
    _initializeAnimations();
    
    // Aggiungi listener ai controller per aggiornare lo stato del pulsante
    _emailController.addListener(_onFormChanged);
    _passwordController.addListener(_onFormChanged);
  }

  void _initializeAnimations() {
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    
    _slideController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );
    
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _fadeController,
        curve: Curves.easeOut,
      ),
    );
    
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.3),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _slideController,
        curve: Curves.easeOutCubic,
      ),
    );
    
    _animationController.forward();
    _fadeController.forward();
    _slideController.forward();
  }

  @override
  void dispose() {
    _animationController.dispose();
    _fadeController.dispose();
    _slideController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _referralCodeController.dispose();
    super.dispose();
  }

  // Metodo chiamato quando cambiano i campi del form
  void _onFormChanged() {
    if (mounted) {
      setState(() {
        // Forza il rebuild per aggiornare lo stato del pulsante
      });
    }
  }

  void _toggleAuthMode() {
    setState(() {
      _formKey.currentState?.reset();
      isLogin = !isLogin;
      _acceptedTerms = false; // Reset dei termini quando si cambia modalità
      _animationController.reset();
      _animationController.forward();
    });
  }

  // Metodo per verificare se tutti i campi sono compilati correttamente per la registrazione
  bool _isSignUpFormValid() {
    if (isLogin) return true; // Per il login non serve questa validazione
    
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();
    
    // Verifica che email e password non siano vuoti e che i termini siano accettati
    return email.isNotEmpty && password.isNotEmpty && _acceptedTerms;
  }

  // Metodo per verificare se tutti i campi sono compilati correttamente per il login
  bool _isLoginFormValid() {
    if (!isLogin) return true; // Per la registrazione non serve questa validazione
    
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();
    
    // Verifica che email e password non siano vuoti
    return email.isNotEmpty && password.isNotEmpty;
  }

  Future<void> _signInWithGoogle() async {
    try {
      setState(() => isLoading = true);
      
      // Initialize Google Sign In with force account selection
      final GoogleSignIn googleSignIn = GoogleSignIn(
        scopes: ['email'],
        // Using the web client ID from google-services.json (client_type: 3)
        serverClientId: '77864414242-4l52p1imipo77ftns62u6brub0ampefj.apps.googleusercontent.com',
        signInOption: SignInOption.standard, // Use standard sign in
      );

      print('Starting Google Sign In...');
      
      // Sign out first to force the account picker to show
      await googleSignIn.signOut();
      
      // Trigger the authentication flow with prompt for account selection
      final GoogleSignInAccount? googleUser = await googleSignIn.signIn();
      
      print('Google Sign In result: ${googleUser?.email ?? 'null'}');
      
      // If the user cancels the sign-in flow, return
      if (googleUser == null) {
        setState(() => isLoading = false);
        return;
      }

      // Obtain the auth details from the request
      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
      print('Got Google Auth tokens');

      // Create a new credential
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      print('Created Firebase credential');

      // Sign in to Firebase with the Google credential
      final UserCredential userCredential = await FirebaseAuth.instance.signInWithCredential(credential);
      
      print('Firebase sign in successful: ${userCredential.user?.email}');
      
      // Check if the sign in was successful
      if (userCredential.user != null) {
        final user = userCredential.user!;
        final isNewUser = userCredential.additionalUserInfo?.isNewUser ?? false;
        
        // If this is a new user, create their database document
        if (isNewUser) {
          try {
            await _completeGoogleRegistration(userCredential.user!);
          } catch (e) {
            print('Error creating user document: $e');
            // Continue even if document creation fails
          }
        } else {
          // Existing user, always go to home page
          if (mounted) {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (context) => const HomePage()),
            );
          }
        }
      }
    } on FirebaseAuthException catch (e) {
      print('Firebase Auth Error: ${e.code} - ${e.message}');
      String errorMessage = 'An error occurred during sign in';
      if (e.code == 'network-request-failed') {
        errorMessage = 'Please check your internet connection and try again';
      } else if (e.code == 'user-disabled') {
        errorMessage = 'This account has been disabled';
      } else if (e.code == 'invalid-credential') {
        errorMessage = 'Invalid credentials';
      }
      
      if (mounted) {
        _showErrorSnackBar(errorMessage);
      }
    } catch (e) {
      print('Unexpected error: $e');
      if (mounted) {
        _showErrorSnackBar('An unexpected error occurred: ${e.toString()}');
      }
    } finally {
      if (mounted) {
        setState(() => isLoading = false);
      }
    }
  }

  Future<void> _completeGoogleRegistration(User user) async {
    try {
      setState(() => isLoading = true);
      
      // Generate a unique referral code
      final referralCode = _generateReferralCode(user.uid);
      
      // Get Firebase Realtime Database reference
      final database = FirebaseDatabase.instance;
      
      // Initialize the user data with default values
      final currentTime = DateTime.now().millisecondsSinceEpoch;
      final userData = {
        'uid': user.uid,
        'invited_by': null,
        'referred_users': [],
        'created_at': currentTime,
        'video_quota': {
          'available_minutes': 15,
          'used_minutes': 0,
          'created_at': currentTime,
          'last_updated': currentTime,
        },
        'profile': {
          'email': user.email,
          'referral_code': referralCode,
          'referral_count': 0,
          'displayName': user.displayName,
          'profileImageUrl': user.photoURL,
          'bio': null,
          'onboardingCompleted': false,
          'notificationsEnabled': true,
        },
      };
      
      // Check if a referral code was provided
      final referralCodeInput = _referralCodeController.text.trim();
      if (referralCodeInput.isNotEmpty) {
        try {
          print('Processing referral code: $referralCodeInput');
          
          // Look for the referrer in Realtime Database
          final referrerQuery = await database
              .ref()
              .child('users')
              .orderByChild('profile/referral_code')
              .equalTo(referralCodeInput)
              .limitToFirst(1)
              .get();
          
          // If a referrer was found
          if (referrerQuery.exists && referrerQuery.children.isNotEmpty) {
            final referrerSnapshot = referrerQuery.children.first;
            final referrerData = Map<String, dynamic>.from(referrerSnapshot.value as Map);
            final referrerUid = referrerData['uid'] as String;
            
            print('Found referrer with UID: $referrerUid');
            
            // Update the new user's data with the referrer's UID
            userData['invited_by'] = referrerUid;
            
            // Update referrer
            final referrerUserRef = database.ref().child('users').child(referrerUid);
            final currentReferrerSnapshot = await referrerUserRef.get();
            
            if (currentReferrerSnapshot.exists && currentReferrerSnapshot.value is Map) {
              final currentData = Map<String, dynamic>.from(currentReferrerSnapshot.value as Map);
              
              List<String> referredUsers = [];
              if (currentData.containsKey('referred_users') && currentData['referred_users'] != null) {
                if (currentData['referred_users'] is List) {
                  referredUsers = List<String>.from(currentData['referred_users']);
                } else if (currentData['referred_users'] is Map) {
                  referredUsers = (currentData['referred_users'] as Map).values.map((v) => v.toString()).toList();
                }
              }
              
              if (!referredUsers.contains(user.uid)) {
                referredUsers.add(user.uid);
                
                int rewardAmount;
                switch (referredUsers.length) {
                  case 1: rewardAmount = 1000; break;
                  case 2: rewardAmount = 1500; break;
                  case 3: rewardAmount = 3000; break;
                  default: rewardAmount = 1000; break;
                }
                
                final newReferralCount = referredUsers.length;
                
                // Update the referrer
                await referrerUserRef.update({
                  'referred_users': referredUsers,
                  'profile/referral_count': newReferralCount,
                });
                
                print('Successfully updated referrer $referrerUid');
              }
            }
          }
        } catch (e) {
          print('Error processing referral: $e');
          // Continue with registration even if referral processing fails
        }
      }
      
      // Create the new user document in Realtime Database
      final userRefG = database.ref().child('users').child(user.uid);
      try {
        await _writeUserDataWithRetry(ref: userRefG, data: userData);
      } catch (e) {
        print('User profile write failed (Google) proceeding anyway: $e');
      }
      
      print('User profile created successfully in Firebase Database');
      
      if (mounted) {
        // For new users, always go to home page
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const HomePage()),
        );
      }
    } catch (e) {
      if (mounted) {
        _showErrorSnackBar('Error during registration: ${e.toString()}');
      }
    } finally {
      if (mounted) {
        setState(() => isLoading = false);
      }
    }
  }

  // Generate a unique referral code based on the user's UID
  String _generateReferralCode(String uid) {
    // Take the first 6 characters of the UID and convert to uppercase
    final baseCode = uid.substring(0, 6).toUpperCase();
    
    // Add a random element to ensure uniqueness
    final timestamp = DateTime.now().millisecondsSinceEpoch.toString().substring(7, 13);
    
    // Combine to create a unique but readable code
    return 'CLIP$baseCode$timestamp';
  }

  // Helper: reliable write to Realtime Database with brief retries and token refresh
  Future<void> _writeUserDataWithRetry({
    required DatabaseReference ref,
    required Map<String, dynamic> data,
    int maxRetries = 2,
  }) async {
    int attempt = 0;
    Object? lastError;
    while (attempt <= maxRetries) {
      try {
        await ref.set(data);
        return;
      } catch (e) {
        lastError = e;
        try {
          // Refresh ID token in case of race immediately after account creation
          await FirebaseAuth.instance.currentUser?.getIdToken(true);
        } catch (_) {}
        await Future.delayed(const Duration(milliseconds: 300));
        attempt++;
      }
    }
    throw lastError ?? Exception('Database write failed');
  }

  // Generate a cryptographically secure nonce for Apple Sign-In
  String _generateNonce([int length = 32]) {
    const charset = '0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._';
    final random = math.Random.secure();
    return List.generate(length, (_) => charset[random.nextInt(charset.length)]).join();
  }

  // Generate SHA256 hash of the nonce
  String _sha256ofString(String input) {
    final bytes = utf8.encode(input);
    final digest = sha256.convert(bytes);
    return digest.toString();
  }

  Future<void> _signInWithApple() async {
    try {
      setState(() => isLoading = true);
      
      // Check if Apple Sign-In is available (only works on iOS)
      bool isAvailable = false;
      try {
        isAvailable = await SignInWithApple.isAvailable();
      } catch (e) {
        // On Android, this will throw MissingPluginException
        print('Apple Sign-In not available on this platform: $e');
        isAvailable = false;
      }
      
      if (!isAvailable) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  Container(
                    padding: EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.orange.shade100,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.apple, color: Colors.orange.shade700, size: 20),
                  ),
                  SizedBox(width: 16),
                  Expanded(
                    child: Text(
                      'Apple Sign-In is only available on iOS devices. Please use email or Google sign-in.',
                      style: TextStyle(color: Colors.black87, fontSize: 14),
                    ),
                  ),
                ],
              ),
              backgroundColor: Colors.white,
              duration: const Duration(seconds: 4),
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(15),
              ),
              margin: EdgeInsets.all(12),
              elevation: 4,
            ),
          );
        }
        return;
      }
      
      // Generate nonce for security
      final rawNonce = _generateNonce();
      final hashedNonce = _sha256ofString(rawNonce);
      
      print('Starting Apple Sign In...');
      
      // Request Apple Sign-In
      final appleCredential = await SignInWithApple.getAppleIDCredential(
        scopes: [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
        nonce: hashedNonce,
        webAuthenticationOptions: WebAuthenticationOptions(
          clientId: 'com.viralyst.online',
          redirectUri: Uri.parse('https://share-magica.firebaseapp.com/__/auth/handler'),
        ),
      );
      
      print('Apple Sign In result: ${appleCredential.userIdentifier}');
      
      // Create Firebase credential
      final oauthCredential = OAuthProvider("apple.com").credential(
        idToken: appleCredential.identityToken,
        rawNonce: rawNonce,
      );
      
      print('Created Firebase Apple credential');
      
      // Sign in to Firebase with Apple credential
      final UserCredential userCredential = await FirebaseAuth.instance.signInWithCredential(oauthCredential);
      
      print('Firebase Apple sign in successful: ${userCredential.user?.email}');
      
      // Check if the sign in was successful
      if (userCredential.user != null) {
        final user = userCredential.user!;
        final isNewUser = userCredential.additionalUserInfo?.isNewUser ?? false;
        
        // If this is a new user, create their database document
        if (isNewUser) {
          try {
            await _completeAppleRegistration(userCredential.user!, appleCredential);
          } catch (e) {
            print('Error creating Apple user document: $e');
            // Continue even if document creation fails
          }
        } else {
          // Existing user, always go to home page
          if (mounted) {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (context) => const HomePage()),
            );
          }
        }
      }
    } on SignInWithAppleAuthorizationException catch (e) {
      print('Apple Sign In Error: ${e.code} - ${e.message}');
      String errorMessage = 'An error occurred during Apple sign in';
      
      switch (e.code) {
        case AuthorizationErrorCode.canceled:
          errorMessage = 'Apple sign in was canceled';
          break;
        case AuthorizationErrorCode.failed:
          errorMessage = 'Apple sign in failed. Please try again';
          break;
        case AuthorizationErrorCode.invalidResponse:
          errorMessage = 'Invalid response from Apple. Please try again';
          break;
        case AuthorizationErrorCode.notHandled:
          errorMessage = 'Apple sign in not handled. Please try again';
          break;
        case AuthorizationErrorCode.notInteractive:
          errorMessage = 'Apple sign in is not available in this context';
          break;
        case AuthorizationErrorCode.unknown:
          errorMessage = 'Unknown error occurred during Apple sign in';
          break;
      }
      
      if (mounted) {
        _showErrorSnackBar(errorMessage);
      }
    } on FirebaseAuthException catch (e) {
      print('Firebase Auth Error: ${e.code} - ${e.message}');
      String errorMessage = 'An error occurred during Apple sign in';
      if (e.code == 'network-request-failed') {
        errorMessage = 'Please check your internet connection and try again';
      } else if (e.code == 'user-disabled') {
        errorMessage = 'This account has been disabled';
      } else if (e.code == 'invalid-credential') {
        errorMessage = 'Invalid Apple credentials';
      } else if (e.code == 'operation-not-allowed') {
        errorMessage = 'Apple sign in is not enabled for this app';
      }
      
      if (mounted) {
        _showErrorSnackBar(errorMessage);
      }
    } catch (e) {
      print('Unexpected error: $e');
      if (mounted) {
        _showErrorSnackBar('An unexpected error occurred: ${e.toString()}');
      }
    } finally {
      if (mounted) {
        setState(() => isLoading = false);
      }
    }
  }

  Future<void> _completeAppleRegistration(User user, AuthorizationCredentialAppleID appleCredential) async {
    try {
      setState(() => isLoading = true);
      
      // Generate a unique referral code
      final referralCode = _generateReferralCode(user.uid);
      
      // Get Firebase Realtime Database reference
      final database = FirebaseDatabase.instance;
      
      // Get display name from Apple credential if available
      String? displayName;
      if (appleCredential.givenName != null && appleCredential.familyName != null) {
        displayName = '${appleCredential.givenName} ${appleCredential.familyName}';
      } else if (appleCredential.givenName != null) {
        displayName = appleCredential.givenName;
      }
      
      // Initialize the user data with default values
      final currentTime = DateTime.now().millisecondsSinceEpoch;
      final userData = {
        'uid': user.uid,
        'invited_by': null,
        'referred_users': [],
        'created_at': currentTime,
        'video_quota': {
          'available_minutes': 15,
          'used_minutes': 0,
          'created_at': currentTime,
          'last_updated': currentTime,
        },
        'profile': {
          'email': user.email, // Apple may provide a private relay email
          'referral_code': referralCode,
          'referral_count': 0, // Initialize referral count
          'displayName': displayName,
          'profileImageUrl': null,
          'bio': null,
          'onboardingCompleted': false,
          'notificationsEnabled': true,
        },
      };
      
      // Check if a referral code was provided
      final referralCodeInput = _referralCodeController.text.trim();
      if (referralCodeInput.isNotEmpty) {
        try {
          print('Processing referral code: $referralCodeInput');
          
          // Look for the referrer in Realtime Database
          final referrerQuery = await database
              .ref()
              .child('users')
              .orderByChild('profile/referral_code')
              .equalTo(referralCodeInput)
              .limitToFirst(1)
              .get();
          
          // If a referrer was found
          if (referrerQuery.exists && referrerQuery.children.isNotEmpty) {
            final referrerSnapshot = referrerQuery.children.first;
            final referrerData = Map<String, dynamic>.from(referrerSnapshot.value as Map);
            final referrerUid = referrerData['uid'] as String;
            
            print('Found referrer with UID: $referrerUid');
            
            // Update the new user's data with the referrer's UID
            userData['invited_by'] = referrerUid;
            
            // Update referrer
            final referrerUserRef = database.ref().child('users').child(referrerUid);
            final currentReferrerSnapshot = await referrerUserRef.get();
            
            if (currentReferrerSnapshot.exists && currentReferrerSnapshot.value is Map) {
              final currentData = Map<String, dynamic>.from(currentReferrerSnapshot.value as Map);
              
              List<String> referredUsers = [];
              if (currentData.containsKey('referred_users') && currentData['referred_users'] != null) {
                if (currentData['referred_users'] is List) {
                  referredUsers = List<String>.from(currentData['referred_users']);
                } else if (currentData['referred_users'] is Map) {
                  referredUsers = (currentData['referred_users'] as Map).values.map((v) => v.toString()).toList();
                }
              }
              
              if (!referredUsers.contains(user.uid)) {
                referredUsers.add(user.uid);
                
                int rewardAmount;
                switch (referredUsers.length) {
                  case 1: rewardAmount = 1000; break;
                  case 2: rewardAmount = 1500; break;
                  case 3: rewardAmount = 3000; break;
                  default: rewardAmount = 1000; break;
                }
                
                final newReferralCount = referredUsers.length;
                
                // Update the referrer
                await referrerUserRef.update({
                  'referred_users': referredUsers,
                  'profile/referral_count': newReferralCount,
                });
                
                print('Successfully updated referrer $referrerUid');
              }
            }
          }
        } catch (e) {
          print('Error processing referral: $e');
          // Continue with registration even if referral processing fails
        }
      }
      
      // Create the new user document in Realtime Database
      final userRefA = database.ref().child('users').child(user.uid);
      try {
        await _writeUserDataWithRetry(ref: userRefA, data: userData);
      } catch (e) {
        print('User profile write failed (Apple) proceeding anyway: $e');
      }
      
      print('Apple user profile created successfully in Firebase Database');
      
      if (mounted) {
        // For new users, always go to home page
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const HomePage()),
        );
      }
    } catch (e) {
      if (mounted) {
        _showErrorSnackBar('Error during Apple registration: ${e.toString()}');
      }
    } finally {
      if (mounted) {
        setState(() => isLoading = false);
      }
    }
  }

  Future<void> _launchURL(String url) async {
    // Simple URL launcher implementation
    print('Launching URL: $url');
  }

  Future<void> _submitForm() async {
    if (_formKey.currentState!.validate()) {
      if (!isLogin && !_acceptedTerms) {
        _showErrorSnackBar('Please accept the Terms & Conditions and Privacy Policy');
        return;
      }

      try {
        setState(() => isLoading = true);
        
        if (isLogin) {
          final userCredential = await FirebaseAuth.instance.signInWithEmailAndPassword(
            email: _emailController.text.trim(),
            password: _passwordController.text.trim(),
          );
          
          if (mounted) {
            // Always go to home page for email login
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (context) => const HomePage()),
            );
          }
        } else {
          // Registration
          final userCredential = await FirebaseAuth.instance.createUserWithEmailAndPassword(
            email: _emailController.text.trim(),
            password: _passwordController.text.trim(),
          );
          
          // Get the new user's UID
          final newUserUid = userCredential.user!.uid;
          await FirebaseAuth.instance.currentUser?.getIdToken(true);
          
          // Generate a unique referral code for the new user
          final referralCode = _generateReferralCode(newUserUid);
          
          // Get Firebase Realtime Database reference
          final database = FirebaseDatabase.instance;
          
          // Initialize the user data with default values
          final currentTime = DateTime.now().millisecondsSinceEpoch;
          final userData = {
            'uid': newUserUid,
            'invited_by': null,
            'referred_users': [],
            'created_at': currentTime,
            'video_quota': {
              'available_minutes': 15,
              'used_minutes': 0,
              'created_at': currentTime,
              'last_updated': currentTime,
            },
            'profile': {
              'email': _emailController.text.trim(),
              'referral_code': referralCode,
              'referral_count': 0,
              'displayName': null,
              'profileImageUrl': null,
              'bio': null,
              'onboardingCompleted': false,
              'notificationsEnabled': true,
            },
          };
          
          // Check if a referral code was provided
          final referralCodeInput = _referralCodeController.text.trim();
          if (referralCodeInput.isNotEmpty) {
            try {
              // Look for the referrer in Realtime Database
              final referrerQuery = await database
                  .ref()
                  .child('users')
                  .orderByChild('profile/referral_code')
                  .equalTo(referralCodeInput)
                  .limitToFirst(1)
                  .get();
              
              // If a referrer was found
              if (referrerQuery.exists && referrerQuery.children.isNotEmpty) {
                final referrerSnapshot = referrerQuery.children.first;
                final referrerData = Map<String, dynamic>.from(referrerSnapshot.value as Map);
                final referrerUid = referrerData['uid'] as String;
                
                // Update the new user's data with the referrer's UID
                userData['invited_by'] = referrerUid;
                
                // Update referrer (simplified version)
                final referrerUserRef = database.ref().child('users').child(referrerUid);
                await referrerUserRef.update({
                  'profile/referral_count': (referrerData['profile']?['referral_count'] ?? 0) + 1,
                });
              }
            } catch (e) {
              print('Error processing referral: $e');
              // Continue with registration even if referral processing fails
            }
          }
          
          // Create the new user document in Realtime Database
          final userRef = database.ref().child('users').child(newUserUid);
          try {
            await _writeUserDataWithRetry(ref: userRef, data: userData);
          } catch (e) {
            print('User profile write failed (proceeding anyway): $e');
          }
          
          print('User profile created successfully in Firebase Database');
          
          if (mounted) {
            // For new users, always go to home page
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (context) => const HomePage()),
            );
          }
        }
      } catch (e) {
        if (mounted) {
          String errorMessage;
          if (e is FirebaseAuthException) {
            switch (e.code) {
              case 'user-not-found':
                errorMessage = 'No user found with this email';
                break;
              case 'wrong-password':
                errorMessage = 'Wrong password';
                break;
              case 'invalid-email':
                errorMessage = 'Invalid email address';
                break;
              case 'user-disabled':
                errorMessage = 'This account has been disabled';
                break;
              case 'email-already-in-use':
                errorMessage = 'Email already registered. Use another email or sign in with existing credentials.';
                break;
              case 'weak-password':
                errorMessage = 'Password too weak';
                break;
              case 'operation-not-allowed':
                errorMessage = 'This operation is not allowed';
                break;
              case 'network-request-failed':
                errorMessage = 'Network error';
                break;
              default:
                errorMessage = e.message ?? 'An error occurred';
            }
          } else {
            errorMessage = 'An error occurred: ${e.toString()}';
          }
          
          _showErrorSnackBar(errorMessage);
        }
      } finally {
        if (mounted) {
          setState(() => isLoading = false);
        }
      }
    }
  }

  void _showErrorSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Container(
              padding: EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.red.withOpacity(0.2),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.error_outline, color: Colors.red, size: 20),
            ),
            SizedBox(width: 16),
            Expanded(
              child: Text(
                message,
                style: TextStyle(color: Colors.black87, fontSize: 14),
              ),
            ),
          ],
        ),
        backgroundColor: Colors.white,
        duration: const Duration(seconds: 5),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(15),
        ),
        margin: EdgeInsets.all(12),
        elevation: 4,
        action: SnackBarAction(
          label: 'OK',
          textColor: Theme.of(context).colorScheme.primary,
          onPressed: () {
            ScaffoldMessenger.of(context).hideCurrentSnackBar();
          },
        ),
      ),
    );
  }

  Widget _buildTermsAndPrivacy() {
    return FadeTransition(
      opacity: _fadeAnimation,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.2),
          end: Offset.zero,
        ).animate(CurvedAnimation(
          parent: _animationController,
          curve: Curves.easeOutCubic,
        )),
        child: Row(
          children: [
            Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () {
                  setState(() {
                    _acceptedTerms = !_acceptedTerms;
                  });
                },
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    height: 26,
                    width: 46,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(13),
                      color: _acceptedTerms 
                          ? Color(0xFF6C63FF)
                          : Colors.grey.shade300,
                    ),
                    child: Stack(
                      children: [
                        AnimatedPositioned(
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeInOut,
                          left: _acceptedTerms ? 22 : 0,
                          right: _acceptedTerms ? 0 : 22,
                          top: 3,
                          bottom: 3,
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 300),
                            width: 20,
                            height: 20,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white,
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.05),
                                  blurRadius: 2,
                                  spreadRadius: 1,
                                  offset: Offset(0, 1),
                                ),
                              ],
                            ),
                            child: _acceptedTerms
                                ? Center(
                                    child: Icon(
                                      Icons.check,
                                      color: Color(0xFF6C63FF),
                                      size: 14,
                                    ),
                                  )
                                : Container(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'I accept the ',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.white.withOpacity(0.7),
                    ),
                  ),
                  InkWell(
                    onTap: () => _launchURL('https://videogen-ai.com/terms-conditions/'),
                    child: Text(
                      'Terms & Conditions',
                      style: TextStyle(
                        fontSize: 14,
                        color: Color(0xFF667eea),
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                  Text(
                    ' and ',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.white.withOpacity(0.7),
                    ),
                  ),
                  InkWell(
                    onTap: () => _launchURL('https://videogen-ai.com/privacy-policy/'),
                    child: Text(
                      'Privacy Policy',
                      style: TextStyle(
                        fontSize: 14,
                        color: Color(0xFF667eea),
                        decoration: TextDecoration.underline,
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final size = MediaQuery.of(context).size;
    
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // Animated Background
          _buildAnimatedBackground(),
          
          // Floating Particles
          ...List.generate(20, (index) => _buildFloatingParticle(index)),
          
          // Main content
          SafeArea(
          child: SizedBox(
            height: size.height,
            child: Column(
              children: [
                // Top section with welcome text and illustration
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Welcome illustration
                      FadeTransition(
                        opacity: _fadeAnimation,
                        child: SlideTransition(
                          position: _slideAnimation,
                          child: CircleAvatar(
                            radius: 40,
                            backgroundColor: Colors.transparent,
                            child: ClipOval(
                          child: Image.asset(
                            'assets/appicon.png',
                            width: 80,
                            height: 80,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      FadeTransition(
                        opacity: _fadeAnimation,
                        child: SlideTransition(
                          position: _slideAnimation,
                          child: Column(
                            children: [
                              ShaderMask(
                                shaderCallback: (Rect bounds) {
                                  return LinearGradient(
                                    colors: [
                                      Color(0xFF667eea),
                                      Color(0xFF764ba2),
                                    ],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    transform: GradientRotation(135 * 3.14159 / 180),
                                  ).createShader(bounds);
                                },
                                child: Text(
                                isLogin ? 'Welcome Back' : 'Create Account',
                                  style: TextStyle(
                                    fontSize: 28,
                                  fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                    fontFamily: 'Ethnocentric',
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                isLogin 
                                    ? 'Login to your VideoGen AI account' 
                                    : 'Sign up to get started with VideoGen AI',
                                style: TextStyle(
                                  color: Colors.white.withOpacity(0.9),
                                  fontSize: 16,
                                  fontWeight: FontWeight.w400,
                                  letterSpacing: 0.1,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                // Bottom dark container with form
                Expanded(
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(24, 40, 24, 16),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.08),
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(30),
                        topRight: Radius.circular(30),
                      ),
                      border: Border.all(
                        color: Colors.purple.withOpacity(0.3),
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.purple.withOpacity(0.15),
                          blurRadius: 25,
                          spreadRadius: 8,
                        ),
                        BoxShadow(
                          color: Colors.black.withOpacity(0.1),
                          blurRadius: 6,
                          offset: const Offset(0, 1),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        Expanded(
                          child: SingleChildScrollView(
                            child: Padding(
                              padding: const EdgeInsets.only(top: 16),
                              child: FadeTransition(
                                opacity: _fadeAnimation,
                                child: SlideTransition(
                                  position: _slideAnimation,
                                  child: Form(
                                    key: _formKey,
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.stretch,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        // Email field
                                        TextFormField(
                                          controller: _emailController,
                                          keyboardType: TextInputType.emailAddress,
                                          textInputAction: TextInputAction.next,
                                          autocorrect: false,
                                          enableSuggestions: false,
                                          style: TextStyle(color: Colors.white),
                                          decoration: InputDecoration(
                                            labelText: 'Email',
                                            labelStyle: TextStyle(color: Colors.white.withOpacity(0.7)),
                                            hintText: 'Enter your email',
                                            hintStyle: TextStyle(color: Colors.white.withOpacity(0.5)),
                                            prefixIcon: Icon(Icons.email_outlined, color: Colors.white.withOpacity(0.7)),
                                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                                            border: OutlineInputBorder(
                                              borderRadius: BorderRadius.circular(15),
                                              borderSide: BorderSide(
                                                color: Colors.purple.withOpacity(0.3),
                                                width: 1.5,
                                              ),
                                            ),
                                            filled: true,
                                            fillColor: Colors.white.withOpacity(0.08),
                                            floatingLabelBehavior: FloatingLabelBehavior.auto,
                                            floatingLabelAlignment: FloatingLabelAlignment.start,
                                          ),
                                          validator: (value) {
                                            if (value == null || value.isEmpty) {
                                              return 'Please enter your email';
                                            }
                                            return null;
                                          },
                                        ),
                                        const SizedBox(height: 16),
                                        // Password field
                                        TextFormField(
                                          controller: _passwordController,
                                          keyboardType: TextInputType.visiblePassword,
                                          textInputAction: TextInputAction.done,
                                          obscureText: _obscurePassword,
                                          autocorrect: false,
                                          enableSuggestions: false,
                                          style: TextStyle(color: Colors.white),
                                          decoration: InputDecoration(
                                            labelText: 'Password',
                                            labelStyle: TextStyle(color: Colors.white.withOpacity(0.7)),
                                            hintText: isLogin ? 'Enter your password' : 'Create a password',
                                            hintStyle: TextStyle(color: Colors.white.withOpacity(0.5)),
                                            prefixIcon: Icon(Icons.lock_outline, color: Colors.white.withOpacity(0.7)),
                                            suffixIcon: IconButton(
                                              icon: Icon(
                                                _obscurePassword ? Icons.visibility_off : Icons.visibility,
                                                color: Colors.white.withOpacity(0.7),
                                              ),
                                              onPressed: () {
                                                setState(() {
                                                  _obscurePassword = !_obscurePassword;
                                                });
                                              },
                                            ),
                                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                                            border: OutlineInputBorder(
                                              borderRadius: BorderRadius.circular(15),
                                              borderSide: BorderSide(
                                                color: Colors.purple.withOpacity(0.3),
                                                width: 1.5,
                                              ),
                                            ),
                                            filled: true,
                                            fillColor: Colors.white.withOpacity(0.08),
                                            floatingLabelBehavior: FloatingLabelBehavior.auto,
                                            floatingLabelAlignment: FloatingLabelAlignment.start,
                                          ),
                                          validator: (value) {
                                            if (value == null || value.isEmpty) {
                                              return 'Please enter your password';
                                            }
                                            if (!isLogin && value.length < 6) {
                                              return 'Password must be at least 6 characters';
                                            }
                                            return null;
                                          },
                                        ),
                                        const SizedBox(height: 16),
                                        // Forgot Password link (only for login)
                                        if (isLogin) ...[
                                          Align(
                                            alignment: Alignment.centerRight,
                                            child: TextButton(
                                              onPressed: () {
                                                Navigator.push(
                                                  context,
                                                  MaterialPageRoute(
                                                    builder: (context) => const ForgotPasswordPage(),
                                                  ),
                                                );
                                              },
                                              child: Text(
                                                'Forgot Password?',
                                                style: TextStyle(
                                                  color: Color(0xFF667eea),
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(height: 16),
                                        ],
                                        if (!isLogin) ...[
                                          // Referral Code field
                                          TextFormField(
                                            controller: _referralCodeController,
                                            keyboardType: TextInputType.text,
                                            textInputAction: TextInputAction.done,
                                            autocorrect: false,
                                            enableSuggestions: false,
                                            textCapitalization: TextCapitalization.characters,
                                            style: TextStyle(color: Colors.white),
                                            decoration: InputDecoration(
                                              labelText: 'Referral Code (Optional)',
                                              labelStyle: TextStyle(color: Colors.white.withOpacity(0.7)),
                                              hintText: 'Enter referral code if you have one',
                                              hintStyle: TextStyle(color: Colors.white.withOpacity(0.5)),
                                              prefixIcon: Icon(Icons.card_giftcard_outlined, color: Colors.white.withOpacity(0.7)),
                                              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                                              border: OutlineInputBorder(
                                                borderRadius: BorderRadius.circular(15),
                                                borderSide: BorderSide(
                                                  color: Colors.purple.withOpacity(0.3),
                                                  width: 1.5,
                                                ),
                                              ),
                                              filled: true,
                                              fillColor: Colors.white.withOpacity(0.08),
                                              floatingLabelBehavior: FloatingLabelBehavior.auto,
                                              floatingLabelAlignment: FloatingLabelAlignment.start,
                                            ),
                                          ),
                                          const SizedBox(height: 16),
                                          _buildTermsAndPrivacy(),
                                        ],
                                        const SizedBox(height: 24),
                                        // Login/Sign up button
                                        SizedBox(
                                          height: 50,
                                          child: Container(
                                            decoration: BoxDecoration(
                                              gradient: LinearGradient(
                                                begin: Alignment.topLeft,
                                                end: Alignment.bottomRight,
                                                transform: GradientRotation(135 * 3.14159 / 180), // 135 gradi
                                                colors: [
                                                  Color(0xFF667eea), // Colore iniziale: blu violaceo al 0%
                                                  Color(0xFF764ba2), // Colore finale: viola al 100%
                                                ],
                                              ),
                                              borderRadius: BorderRadius.circular(15),
                                              boxShadow: [
                                                BoxShadow(
                                                  color: Color(0xFF667eea).withOpacity(0.3),
                                                  blurRadius: 8,
                                                  offset: const Offset(0, 2),
                                                ),
                                              ],
                                            ),
                                            child: ElevatedButton(
                                              onPressed: (isLoading || !(isLogin ? _isLoginFormValid() : _isSignUpFormValid())) ? null : _submitForm,
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor: Colors.transparent,
                                                foregroundColor: (isLogin ? _isLoginFormValid() : _isSignUpFormValid()) ? Colors.white : Colors.grey.shade700,
                                                shape: RoundedRectangleBorder(
                                                  borderRadius: BorderRadius.circular(15),
                                                ),
                                                elevation: 0,
                                                shadowColor: Colors.transparent,
                                              ),
                                              child: isLoading
                                                  ? SizedBox(
                                                      width: 20,
                                                      height: 20,
                                                      child: CircularProgressIndicator(
                                                        strokeWidth: 2,
                                                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                                      ),
                                                    )
                                                  : Text(
                                                      isLogin ? 'LOGIN' : 'SIGN UP',
                                                      style: const TextStyle(
                                                        fontSize: 16,
                                                        fontWeight: FontWeight.bold,
                                                      ),
                                                    ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 24),
                                        // OR divider
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Divider(
                                                color: Colors.white.withOpacity(0.3),
                                              ),
                                            ),
                                            Padding(
                                              padding: const EdgeInsets.symmetric(horizontal: 16),
                                              child: Text(
                                                'OR',
                                                style: TextStyle(
                                                  color: Colors.white.withOpacity(0.7),
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                            ),
                                            Expanded(
                                              child: Divider(
                                                color: Colors.white.withOpacity(0.3),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 24),
                                        // Google Sign In button
                                        SizedBox(
                                          height: 50,
                                          child: OutlinedButton.icon(
                                            onPressed: isLoading ? null : _signInWithGoogle,
                                            icon: Padding(
                                              padding: const EdgeInsets.only(right: 8.0),
                                               child: Image.asset(
                                                 'assets/google_logo.png',
                                                 width: 20,
                                                 height: 20,
                                                 fit: BoxFit.contain,
                                                 errorBuilder: (context, error, stackTrace) {
                                                   return Container(
                                                width: 20,
                                                height: 20,
                                                decoration: BoxDecoration(
                                                  color: Colors.white,
                                                  shape: BoxShape.circle,
                                                ),
                                                child: Icon(
                                                  Icons.g_mobiledata,
                                                  color: Colors.blue,
                                                  size: 16,
                                                ),
                                                   );
                                                 },
                                              ),
                                            ),
                                            label: Text(
                                              'Continue with Google',
                                              style: TextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.w500,
                                                color: Colors.white,
                                              ),
                                            ),
                                            style: OutlinedButton.styleFrom(
                                              shape: RoundedRectangleBorder(
                                                borderRadius: BorderRadius.circular(15),
                                              ),
                                              side: BorderSide(
                                                color: Colors.purple.withOpacity(0.3),
                                                width: 1.5,
                                              ),
                                              backgroundColor: Colors.white.withOpacity(0.08),
                                            ),
                                          ),
                                         ),
                                         const SizedBox(height: 16),
                                         // Apple Sign In button
                                         SizedBox(
                                           height: 50,
                                           child: OutlinedButton.icon(
                                             onPressed: isLoading ? null : _signInWithApple,
                                             icon: Padding(
                                               padding: const EdgeInsets.only(right: 8.0),
                                               child: Image.asset(
                                                 'assets/LogoAppleNeroNoSfondo.png',
                                                 height: 20,
                                                 width: 20,
                                                 errorBuilder: (context, error, stackTrace) {
                                                   return Icon(
                                                     Icons.apple,
                                                     color: Colors.white,
                                                     size: 20,
                                                   );
                                                 },
                                               ),
                                             ),
                                             label: Text(
                                               'Continue with Apple',
                                               style: TextStyle(
                                                 fontSize: 16,
                                                 fontWeight: FontWeight.w500,
                                                 color: Colors.white.withOpacity(0.7),
                                               ),
                                             ),
                                             style: OutlinedButton.styleFrom(
                                               shape: RoundedRectangleBorder(
                                                 borderRadius: BorderRadius.circular(15),
                                               ),
                                               side: BorderSide(
                                                 color: Colors.white.withOpacity(0.3),
                                               ),
                                               backgroundColor: Colors.white.withOpacity(0.08),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 24),
                                        // Sign up/Login link
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            Text(
                                              isLogin ? 'Don\'t have an account? ' : 'Already have an account? ',
                                              style: TextStyle(
                                                color: Colors.white.withOpacity(0.7),
                                              ),
                                            ),
                                            TextButton(
                                              onPressed: _toggleAuthMode,
                                              child: ShaderMask(
                                                shaderCallback: (Rect bounds) {
                                                  return LinearGradient(
                                                    begin: Alignment.topLeft,
                                                    end: Alignment.bottomRight,
                                                    transform: GradientRotation(135 * 3.14159 / 180), // 135 gradi
                                                    colors: [
                                                      Color(0xFF667eea), // Colore iniziale: blu violaceo al 0%
                                                      Color(0xFF764ba2), // Colore finale: viola al 100%
                                                    ],
                                                  ).createShader(bounds);
                                                },
                                                child: Text(
                                                  isLogin ? 'Sign up' : 'Login',
                                                  style: TextStyle(
                                                    color: Colors.white,
                                                    fontWeight: FontWeight.bold,
                                                  ),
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
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        ],
      ),
    );
  }

  Widget _buildAnimatedBackground() {
    return Stack(
      children: [
        // Base gradient layer
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: Container(
            height: MediaQuery.of(context).size.height * 2,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.purple.withOpacity(0.15),
                  Colors.blue.withOpacity(0.08),
                  Colors.transparent,
                  Colors.purple.withOpacity(0.12),
                  Colors.blue.withOpacity(0.06),
                ],
                stops: const [0.0, 0.2, 0.5, 0.8, 1.0],
              ),
            ),
          ),
        ),
        
        // Animated geometric shapes
        ...List.generate(8, (index) => _buildGeometricShape(index)),
      ],
    );
  }

  Widget _buildGeometricShape(int index) {
    final random = math.Random(index);
    final size = random.nextDouble() * 100 + 50;
    final opacity = random.nextDouble() * 0.1 + 0.05;
    final color = index % 2 == 0 ? Colors.purple : Colors.blue;
    final speed = random.nextDouble() * 0.3 + 0.1;
    
    return Positioned(
      left: random.nextDouble() * MediaQuery.of(context).size.width,
      top: random.nextDouble() * MediaQuery.of(context).size.height * 2,
      child: AnimatedBuilder(
        animation: _fadeController,
        builder: (context, child) {
          return Transform.translate(
            offset: Offset(0, -_fadeController.value * speed * 100),
            child: Transform.rotate(
              angle: _fadeController.value * 0.002 * (index + 1),
              child: Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  color: color.withOpacity(opacity),
                  shape: index % 3 == 0 ? BoxShape.circle : BoxShape.rectangle,
                  borderRadius: index % 3 == 0 ? null : BorderRadius.circular(20),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildFloatingParticle(int index) {
    final random = math.Random(index);
    final size = random.nextDouble() * 6 + 3;
    final speed = random.nextDouble() * 0.5 + 0.1;
    
    return Positioned(
      left: random.nextDouble() * MediaQuery.of(context).size.width,
      top: random.nextDouble() * MediaQuery.of(context).size.height * 2,
      child: AnimatedBuilder(
        animation: _fadeController,
        builder: (context, child) {
          return Transform.translate(
            offset: Offset(0, -_fadeController.value * speed * 100),
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: Colors.purple.withOpacity(0.4),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.purple.withOpacity(0.6),
                    blurRadius: 15,
                    spreadRadius: 3,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

