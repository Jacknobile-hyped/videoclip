import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'dart:ui';
import 'dart:math' as math;
import 'dart:io';
import 'package:flutter/services.dart';
import 'organization_page.dart';

class CommunityPage extends StatefulWidget {
  const CommunityPage({super.key});

  @override
  State<CommunityPage> createState() => _CommunityPageState();
}

class _CommunityPageState extends State<CommunityPage> with TickerProviderStateMixin, WidgetsBindingObserver {
  final User? _currentUser = FirebaseAuth.instance.currentUser;
  final DatabaseReference _database = FirebaseDatabase.instance.ref();
  
  // Animation controllers
  late AnimationController _fadeController;
  late AnimationController _slideController;
  late AnimationController _bottomSheetController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;
  late Animation<double> _bottomSheetAnimation;
  
  // Form controllers
  final TextEditingController _orgNameController = TextEditingController();
  final TextEditingController _joinCodeController = TextEditingController();
  final TextEditingController _orgDescriptionController = TextEditingController();
  
  // State variables
  bool _isLoading = false;
  bool _isCreatingOrg = false;
  bool _isJoiningOrg = false;
  String? _userOrgCode;
  String? _userOrgName;
  String? _userOrgId;
  String? _userOrgRole;
  bool _hasOrganization = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initializeAnimations();
    _loadUserOrganization();
    _setupUserOrganizationListener();
  }

  void _initializeAnimations() {
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    
    _slideController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );
    
    _bottomSheetController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    
    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeOut,
    ));
    
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.3),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _slideController,
      curve: Curves.easeOutCubic,
    ));
    
    _bottomSheetAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _bottomSheetController,
      curve: Curves.easeOut,
    ));
    
    _fadeController.forward();
    _slideController.forward();
  }

  Future<void> _loadUserOrganization() async {
    if (_currentUser == null) return;
    
    setState(() {
      _isLoading = true;
    });
    
    try {
      final userSnapshot = await _database
          .child('users')
          .child(_currentUser!.uid)
          .child('organization')
          .get();
      
      if (userSnapshot.exists && userSnapshot.value is Map) {
        final orgData = Map<String, dynamic>.from(userSnapshot.value as Map<dynamic, dynamic>);
        setState(() {
          _userOrgCode = orgData['code'];
          _userOrgName = orgData['name'];
          _userOrgId = orgData['id'];
          _userOrgRole = orgData['role'];
          _hasOrganization = true;
          _isLoading = false;
        });
      } else {
        setState(() {
          _hasOrganization = false;
          _isLoading = false;
        });
      }
    } catch (e) {
      print('Error loading user organization: $e');
      setState(() {
        _hasOrganization = false;
        _isLoading = false;
      });
    }
  }

  void _setupUserOrganizationListener() {
    if (_currentUser == null) return;
    
    _database
        .child('users')
        .child(_currentUser!.uid)
        .child('organization')
        .onValue
        .listen((event) {
      if (mounted) {
        if (event.snapshot.exists && event.snapshot.value is Map) {
          final orgData = Map<String, dynamic>.from(event.snapshot.value as Map<dynamic, dynamic>);
          setState(() {
            _userOrgCode = orgData['code'];
            _userOrgName = orgData['name'];
            _userOrgId = orgData['id'];
            _userOrgRole = orgData['role'];
            _hasOrganization = true;
            _isLoading = false;
          });
        } else {
          setState(() {
            _hasOrganization = false;
            _isLoading = false;
          });
        }
      }
    });
  }

  String _generateOrgCode() {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final random = math.Random();
    return List.generate(8, (index) => chars[random.nextInt(chars.length)]).join();
  }

  Future<void> _createOrganization() async {
    if (_orgNameController.text.trim().isEmpty) {
      _showModalSnackBar('Please enter organization name', isError: true, modalContext: context);
      return;
    }
    
    if (_orgNameController.text.trim().length > 20) {
      _showModalSnackBar('Organization name must be 20 characters or less', isError: true, modalContext: context);
      return;
    }
    
    if (_orgDescriptionController.text.trim().length > 1000) {
      _showModalSnackBar('Description must be 1000 characters or less', isError: true, modalContext: context);
      return;
    }
    
    setState(() {
      _isCreatingOrg = true;
    });
    
    try {
      final orgCode = _generateOrgCode();
      // Organization id is the creator uid
      final orgId = _currentUser!.uid;
      
      // Get current user data
      final userSnapshot = await _database.child('users').child(_currentUser!.uid).get();
      final userData = userSnapshot.exists && userSnapshot.value is Map 
          ? Map<String, dynamic>.from(userSnapshot.value as Map<dynamic, dynamic>)
          : <String, dynamic>{};
      
      // Get creator available minutes
      final creatorMinutesSnap = await _database
          .child('users')
          .child(_currentUser!.uid)
          .child('video_quota')
          .child('available_minutes')
          .get();
      final int creatorAvailableMinutes = (creatorMinutesSnap.value is num)
          ? (creatorMinutesSnap.value as num).toInt()
          : 0;
      
      // Create organization in users/users/[uid] path
      await _database.child('users').child('users').child(_currentUser!.uid).child('organizations').set({
        'name': _orgNameController.text.trim(),
        'description': _orgDescriptionController.text.trim(),
        'code': orgCode,
        'createdBy': _currentUser!.uid,
        'createdAt': DateTime.now().millisecondsSinceEpoch,
        'available_minutes': creatorAvailableMinutes,
        'members': {
          _currentUser!.uid: {
            'name': userData['profile']?['displayName'] ?? _currentUser!.displayName ?? 'Unknown User',
            'email': userData['email'] ?? _currentUser!.email ?? 'No email',
            'profileImage': userData['profile']?['profileImageUrl'] ?? 'assets/profile.png',
            'id': _currentUser!.uid,
            'role': 'admin',
            'joinedAt': DateTime.now().millisecondsSinceEpoch,
            'joinedDate': DateTime.now().toIso8601String(),
          }
        }
      });
      
      // Add organization to user
      await _database.child('users').child(_currentUser!.uid).child('organization').set({
        'id': orgId,
        'name': _orgNameController.text.trim(),
        'code': orgCode,
        'role': 'admin',
      });
      
      setState(() {
        _userOrgCode = orgCode;
        _userOrgName = _orgNameController.text.trim();
        _userOrgId = orgId;
        _userOrgRole = 'admin';
        _hasOrganization = true;
        _isCreatingOrg = false;
      });
      
      _orgNameController.clear();
      _orgDescriptionController.clear();
      _bottomSheetController.reverse();
      Navigator.pop(context); // Close the bottom sheet
      
      _showSnackBar('Organization created successfully!', isError: false);
    } catch (e) {
      print('Error creating organization: $e');
      setState(() {
        _isCreatingOrg = false;
      });
      _showSnackBar('Failed to create organization', isError: true);
    }
  }

  Future<void> _joinOrganization() async {
    if (_joinCodeController.text.trim().isEmpty) {
      _showModalSnackBar('Please enter organization code', isError: true, modalContext: context);
      return;
    }
    
    setState(() {
      _isJoiningOrg = true;
    });
    
    try {
      // Find organization by code in users/users path
      final orgSnapshot = await _database
          .child('users')
          .child('users')
          .orderByChild('organizations/code')
          .equalTo(_joinCodeController.text.trim().toUpperCase())
          .get();
      
      if (orgSnapshot.exists && orgSnapshot.value is Map) {
        final orgData = Map<String, dynamic>.from(orgSnapshot.value as Map<dynamic, dynamic>);
        final orgId = orgData.keys.first;
        final orgInfoContainer = Map<String, dynamic>.from(orgData[orgId] as Map<dynamic, dynamic>);
        final orgInfo = Map<String, dynamic>.from((orgInfoContainer['organizations'] ?? {}) as Map);
        
        // Get current user data
        final userSnapshot = await _database.child('users').child(_currentUser!.uid).get();
        final userData = userSnapshot.exists && userSnapshot.value is Map 
            ? Map<String, dynamic>.from(userSnapshot.value as Map<dynamic, dynamic>)
            : <String, dynamic>{};
        
        // Get member available minutes
        final memberMinutesSnap = await _database
            .child('users')
            .child(_currentUser!.uid)
            .child('video_quota')
            .child('available_minutes')
            .get();
        final int memberAvailableMinutes = (memberMinutesSnap.value is num)
            ? (memberMinutesSnap.value as num).toInt()
            : 0;
        
        // Increase organization's available_minutes by member minutes
        await _database
            .child('users')
            .child('users')
            .child(orgId)
            .child('organizations')
            .child('available_minutes')
            .runTransaction((currentValue) {
          final int current = (currentValue is num) ? currentValue.toInt() : 0;
          return Transaction.success(current + memberAvailableMinutes);
        });
        
        // Add user to organization members with detailed info
        await _database.child('users').child('users').child(orgId).child('organizations').child('members').child(_currentUser!.uid).set({
          'name': userData['profile']?['displayName'] ?? _currentUser!.displayName ?? 'Unknown User',
          'email': userData['email'] ?? _currentUser!.email ?? 'No email',
          'profileImage': userData['profile']?['profileImageUrl'] ?? 'assets/profile.png',
          'id': _currentUser!.uid,
          'role': 'member',
          'joinedAt': DateTime.now().millisecondsSinceEpoch,
          'joinedDate': DateTime.now().toIso8601String(),
        });
        
        // Add organization to user
        await _database.child('users').child(_currentUser!.uid).child('organization').set({
          'id': orgId,
          'name': orgInfo['name'],
          'code': orgInfo['code'],
          'role': 'member',
        });
        
        setState(() {
          _userOrgCode = orgInfo['code'];
          _userOrgName = orgInfo['name'];
          _userOrgId = orgId;
          _userOrgRole = 'member';
          _hasOrganization = true;
          _isJoiningOrg = false;
        });
        
        _joinCodeController.clear();
        _bottomSheetController.reverse();
        Navigator.pop(context); // Close the bottom sheet
        _showSnackBar('Successfully joined organization!', isError: false);
      } else {
        setState(() {
          _isJoiningOrg = false;
        });
        _joinCodeController.clear();
        _bottomSheetController.reverse();
        Navigator.pop(context); // Close the bottom sheet
        _showSnackBar('Invalid organization code', isError: true);
      }
    } catch (e) {
      print('Error joining organization: $e');
      setState(() {
        _isJoiningOrg = false;
      });
      _joinCodeController.clear();
      _bottomSheetController.reverse();
      Navigator.pop(context); // Close the bottom sheet
      _showSnackBar('Failed to join organization', isError: true);
    }
  }

  void _showSnackBar(String message, {required bool isError}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : Colors.green,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  void _showModalSnackBar(String message, {required bool isError, required BuildContext modalContext}) {
    showDialog(
      context: modalContext,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.grey[900],
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        content: Container(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(
                isError ? Icons.error : Icons.check_circle,
                color: isError ? Colors.red : Colors.green,
                size: 24,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  message,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(
              'OK',
              style: TextStyle(color: Colors.blue),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _copyToClipboard(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    _showSnackBar('Code copied to clipboard!', isError: false);
  }

  void _showCreateOrgBottomSheet() {
    _bottomSheetController.forward();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _buildCreateOrgBottomSheet(),
    );
  }

  void _showJoinOrgBottomSheet() {
    _bottomSheetController.forward();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _buildJoinOrgBottomSheet(),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) {
      // Refresh data when app comes back to foreground
      _loadUserOrganization();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Refresh data when page is rebuilt (e.g., returning from another page)
    _loadUserOrganization();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _fadeController.dispose();
    _slideController.dispose();
    _bottomSheetController.dispose();
    _orgNameController.dispose();
    _joinCodeController.dispose();
    _orgDescriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    
    if (_isLoading) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            _buildAnimatedBackground(),
            const Center(
              child: CircularProgressIndicator(
                color: Color(0xFF667eea),
              ),
            ),
          ],
        ),
      );
    }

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
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 100),
                  
                  // Community Description Card
                  _buildDescriptionCard(theme, isDark),
                  
                  const SizedBox(height: 32),
                  
                  // Organization Status
                  _buildOrganizationStatus(theme, isDark),
                  
                  const SizedBox(height: 32),
                  
                  // Action Buttons (only show if user doesn't have an organization)
                  if (!_hasOrganization) _buildActionButtons(theme, isDark),
                  
                  const SizedBox(height: 100), // Space for bottom navigation
                ],
              ),
            ),
          ),
          
          // Floating header
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              child: _buildFloatingHeader(theme, isDark),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFloatingHeader(ThemeData theme, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
      margin: const EdgeInsets.only(top: 20, bottom: 8),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.08),
        borderRadius: BorderRadius.circular(25),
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
      child: ClipRRect(
        borderRadius: BorderRadius.circular(25),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Row(
            children: [
              IconButton(
                icon: Icon(
                  Icons.arrow_back,
                  color: Colors.white,
                  size: 24,
                ),
                onPressed: () => Navigator.pop(context),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  'Community',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    letterSpacing: 0.5,
                    fontFamily: 'Ethnocentric',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDescriptionCard(ThemeData theme, bool isDark) {
    return FadeTransition(
      opacity: _fadeAnimation,
      child: SlideTransition(
        position: _slideAnimation,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.08),
            borderRadius: BorderRadius.circular(25),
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
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF667eea), Color(0xFF764ba2)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF667eea).withOpacity(0.3),
                          blurRadius: 8,
                          spreadRadius: 0,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.groups,
                      color: Colors.white,
                      size: 32,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: ShaderMask(
                      shaderCallback: (Rect bounds) {
                        return const LinearGradient(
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
                        'Community Hub',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                          fontSize: 20,
                          letterSpacing: -0.5,
                          fontFamily: 'Ethnocentric',
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Text(
                'Connect with like-minded creators!                   Create or join organizations to collaborate, share resources, and grow together in your AI video creation journey.',
                style: TextStyle(
                  fontSize: 15,
                  color: Colors.white.withOpacity(0.95),
                  height: 1.4,
                  fontWeight: FontWeight.w400,
                  letterSpacing: 0.1,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOrganizationStatus(ThemeData theme, bool isDark) {
    return FadeTransition(
      opacity: _fadeAnimation,
      child: SlideTransition(
        position: _slideAnimation,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.08),
            borderRadius: BorderRadius.circular(25),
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
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    _hasOrganization ? Icons.check_circle : Icons.info_outline,
                    color: _hasOrganization ? Colors.green : Colors.orange,
                    size: 24,
                  ),
                  const SizedBox(width: 12),
                  Text(
                    _hasOrganization ? (_userOrgName ?? 'Current Organization') : 'No Organization',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                      fontFamily: 'Ethnocentric',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (_hasOrganization) ...[
                Row(
                  children: [
                    Text(
                      'Code: $_userOrgCode',
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.white.withOpacity(0.7),
                        fontFamily: 'monospace',
                      ),
                    ),
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: () => _copyToClipboard(_userOrgCode!),
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.3),
                            width: 1,
                          ),
                        ),
                        child: Icon(
                          Icons.copy,
                          color: Colors.white.withOpacity(0.7),
                          size: 14,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF667eea), Color(0xFF764ba2)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'Share this code with others to invite them!',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: GestureDetector(
                    onTap: () async {
                      // Refresh data before navigating
                      await _loadUserOrganization();
                      
                      if (_hasOrganization && _userOrgId != null) {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => OrganizationPage(
                              organizationId: _userOrgId!,
                              organizationName: _userOrgName!,
                              organizationCode: _userOrgCode!,
                              userRole: _userOrgRole!,
                            ),
                          ),
                        ).then((_) {
                          // Refresh data when returning from organization page
                          _loadUserOrganization();
                        });
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(15),
                        border: Border.all(
                          color: Colors.white.withOpacity(0.3),
                          width: 1,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: const [
                          Icon(
                            Icons.visibility,
                            color: Colors.white,
                            size: 18,
                          ),
                          SizedBox(width: 8),
                          Text(
                            'View Organization Details',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ] else ...[
                Text(
                  'You\'re not part of any organization yet. Create one or join an existing one to get started!',
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.white.withOpacity(0.8),
                    height: 1.4,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActionButtons(ThemeData theme, bool isDark) {
    return FadeTransition(
      opacity: _fadeAnimation,
      child: SlideTransition(
        position: _slideAnimation,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Actions',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: Colors.white,
                fontFamily: 'Ethnocentric',
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: _buildActionButton(
                    'Create Organization',
                    Icons.add_circle_outline,
                    () => _showCreateOrgBottomSheet(),
                    theme,
                    isDark,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildActionButton(
                    'Join            Organization',
                    Icons.login,
                    () => _showJoinOrgBottomSheet(),
                    theme,
                    isDark,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionButton(
    String title,
    IconData icon,
    VoidCallback onTap,
    ThemeData theme,
    bool isDark,
  ) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(25),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.08),
            borderRadius: BorderRadius.circular(25),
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
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF667eea), Color(0xFF764ba2)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                  icon,
                  color: Colors.white,
                  size: 28,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCreateOrgBottomSheet() {
    return AnimatedBuilder(
      animation: _bottomSheetAnimation,
      builder: (context, child) {
        return Transform.translate(
          offset: Offset(0, (1 - _bottomSheetAnimation.value) * 300),
          child: Container(
            padding: EdgeInsets.only(
              left: 24,
              right: 24,
              top: 24,
              bottom: MediaQuery.of(context).viewInsets.bottom + 24,
            ),
            decoration: const BoxDecoration(
              color: Colors.black,
              borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.3),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'Create Organization',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    fontFamily: 'Ethnocentric',
                  ),
                ),
                const SizedBox(height: 24),
                _buildTextField(
                  _orgNameController,
                  'Organization Name',
                  Icons.business,
                  maxLength: 20,
                ),
                const SizedBox(height: 16),
                _buildTextField(
                  _orgDescriptionController,
                  'Description (Optional)',
                  Icons.description,
                  maxLines: 3,
                  maxLength: 1000,
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _isCreatingOrg ? null : _createOrganization,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF667eea),
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(25),
                      ),
                    ),
                    child: _isCreatingOrg
                        ? const CircularProgressIndicator(color: Colors.white)
                        : const Text(
                            'Create Organization',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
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

  Widget _buildJoinOrgBottomSheet() {
    return AnimatedBuilder(
      animation: _bottomSheetAnimation,
      builder: (context, child) {
        return Transform.translate(
          offset: Offset(0, (1 - _bottomSheetAnimation.value) * 300),
          child: Container(
            padding: EdgeInsets.only(
              left: 24,
              right: 24,
              top: 24,
              bottom: MediaQuery.of(context).viewInsets.bottom + 24,
            ),
            decoration: const BoxDecoration(
              color: Colors.black,
              borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.3),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'Join Organization',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    fontFamily: 'Ethnocentric',
                  ),
                ),
                const SizedBox(height: 24),
                _buildTextField(
                  _joinCodeController,
                  'Organization Code',
                  Icons.vpn_key,
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _isJoiningOrg ? null : _joinOrganization,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF667eea),
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(25),
                      ),
                    ),
                    child: _isJoiningOrg
                        ? const CircularProgressIndicator(color: Colors.white)
                        : const Text(
                            'Join Organization',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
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

  Widget _buildTextField(
    TextEditingController controller,
    String hintText,
    IconData icon, {
    int maxLines = 1,
    int? maxLength,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.08),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: Colors.purple.withOpacity(0.3),
          width: 1.5,
        ),
      ),
      child: TextField(
        controller: controller,
        maxLines: maxLines,
        maxLength: maxLength,
        style: const TextStyle(color: Colors.white),
        decoration: InputDecoration(
          hintText: hintText,
          hintStyle: TextStyle(color: Colors.white.withOpacity(0.6)),
          prefixIcon: Icon(icon, color: Colors.white.withOpacity(0.7)),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          counterStyle: TextStyle(color: Colors.white.withOpacity(0.5)),
        ),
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
