import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/services.dart';
import 'dart:ui';
import 'dart:math' as math;
import 'organization_history_page.dart';

class OrganizationPage extends StatefulWidget {
  final String organizationId;
  final String organizationName;
  final String organizationCode;
  final String userRole;

  const OrganizationPage({
    super.key,
    required this.organizationId,
    required this.organizationName,
    required this.organizationCode,
    required this.userRole,
  });

  @override
  State<OrganizationPage> createState() => _OrganizationPageState();
}

class _OrganizationPageState extends State<OrganizationPage> with TickerProviderStateMixin {
  final User? _currentUser = FirebaseAuth.instance.currentUser;
  final DatabaseReference _database = FirebaseDatabase.instance.ref();
  
  // Animation controllers
  late AnimationController _fadeController;
  late AnimationController _slideController;
  late AnimationController _expandController;
  late AnimationController _minutesAnimationController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;
  late Animation<double> _expandAnimation;
  late Animation<double> _minutesAnimation;
  
  // State variables
  bool _isLoading = true;
  List<Map<String, dynamic>> _members = [];
  Map<String, dynamic>? _organizationData;
  int _totalMembers = 0;
  bool _isDescriptionExpanded = false;
  int _availableMinutes = 0;
  int _displayedMinutes = 0;
  double _minutesWheelProgress = 0.0;
  bool _hasAnimatedMinutes = false;

  @override
  void initState() {
    super.initState();
    _initializeAnimations();
    _loadOrganizationData();
    _setupMembersListener();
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
    
    _expandController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    
    _minutesAnimationController = AnimationController(
      duration: const Duration(milliseconds: 1500),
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
    
    _expandAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _expandController,
      curve: Curves.easeInOut,
    ));
    
    _minutesAnimation = Tween<double>(
      begin: 0.0,
      end: 0.0,
    ).animate(CurvedAnimation(
      parent: _minutesAnimationController,
      curve: Curves.easeOutCubic,
    ));
    
    // Listener for minutes animation
    _minutesAnimation.addListener(() {
      setState(() {
        // Per il conteggio dei numeri, anima fino al valore reale dei minuti
        _displayedMinutes = (_minutesAnimation.value * _availableMinutes).round();
        // Per la ruota, usa direttamente il valore dell'animazione (0-1)
        _minutesWheelProgress = _minutesAnimation.value;
      });
    });
    
    _fadeController.forward();
    _slideController.forward();
  }

  void _startMinutesAnimation() {
    if (!mounted || _availableMinutes <= 0) return;
    
    // Anima sempre fino a 1.0 per la ruota (100% pieno)
    _minutesAnimation = Tween<double>(
      begin: 0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _minutesAnimationController,
      curve: Curves.easeOutCubic,
    ));
    
    _minutesWheelProgress = 0.0;
    
    _minutesAnimationController.forward(from: 0);
    _hasAnimatedMinutes = true;
  }

  Future<void> _loadOrganizationData() async {
    try {
      final orgSnapshot = await _database
          .child('users')
          .child('users')
          .child(widget.organizationId)
          .child('organizations')
          .get();
      
      if (orgSnapshot.exists && orgSnapshot.value is Map) {
        final orgData = Map<String, dynamic>.from(orgSnapshot.value as Map<dynamic, dynamic>);
        final availableMinutes = (orgData['available_minutes'] as int?) ?? 0;
        
        setState(() {
          _organizationData = orgData;
          _availableMinutes = availableMinutes;
          _isLoading = false;
          _hasAnimatedMinutes = false;
        });
        
        // Start minutes animation
        if (_availableMinutes > 0) {
          _startMinutesAnimation();
        }
        
        // Ensure admin is in members folder
        await _ensureAdminInMembers();
      } else {
        setState(() {
          _isLoading = false;
        });
      }
    } catch (e) {
      print('Error loading organization data: $e');
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _ensureAdminInMembers() async {
    try {
      final orgData = _organizationData;
      if (orgData == null) return;
      
      final createdBy = orgData['createdBy'] as String?;
      if (createdBy == null) return;
      
      // Check if admin is in members
      final memberSnapshot = await _database
          .child('users')
          .child('users')
          .child(widget.organizationId)
          .child('organizations')
          .child('members')
          .child(createdBy)
          .get();
      
      if (!memberSnapshot.exists) {
        // Get admin user data
        final userSnapshot = await _database.child('users').child(createdBy).get();
        final userData = userSnapshot.exists && userSnapshot.value is Map 
            ? Map<String, dynamic>.from(userSnapshot.value as Map<dynamic, dynamic>)
            : <String, dynamic>{};
        
        // Add admin to members with full profile info
        await _database
            .child('users')
            .child('users')
            .child(widget.organizationId)
            .child('organizations')
            .child('members')
            .child(createdBy)
            .set({
              'name': userData['profile']?['displayName'] ?? 'Admin User',
              'email': userData['email'] ?? 'No email',
              'profileImage': userData['profile']?['profileImageUrl'] ?? 'assets/profile.png',
              'id': createdBy,
              'role': 'admin',
              'joinedAt': orgData['createdAt'] ?? DateTime.now().millisecondsSinceEpoch,
              'joinedDate': DateTime.fromMillisecondsSinceEpoch(
                orgData['createdAt'] ?? DateTime.now().millisecondsSinceEpoch
              ).toIso8601String(),
        });
      }
    } catch (e) {
      print('Error ensuring admin in members: $e');
    }
  }

  void _setupMembersListener() {
    _database
        .child('users')
        .child('users')
        .child(widget.organizationId)
        .child('organizations')
        .child('members')
        .onValue
        .listen((event) {
      if (event.snapshot.exists && mounted) {
        final membersData = event.snapshot.value as Map<dynamic, dynamic>;
        _loadMembersDetails(membersData);
      }
    });
  }

  Future<void> _loadMembersDetails(Map<dynamic, dynamic> membersData) async {
    final members = <Map<String, dynamic>>[];
    
    for (final memberId in membersData.keys) {
      try {
        final memberInfo = Map<String, dynamic>.from(membersData[memberId] as Map<dynamic, dynamic>);
        
        // Data is already stored in members with full profile info
        members.add({
          'id': memberInfo['id'] ?? memberId,
          'name': memberInfo['name'] ?? 'Unknown User',
          'email': memberInfo['email'] ?? 'No email',
          'profileImage': memberInfo['profileImage'] ?? 'assets/profile.png',
          'role': memberInfo['role'] ?? 'member',
          'joinedAt': memberInfo['joinedAt'] ?? DateTime.now().millisecondsSinceEpoch,
        });
      } catch (e) {
        print('Error loading member details for $memberId: $e');
      }
    }
    
    // Sort members: admins first, then by join date
    members.sort((a, b) {
      if (a['role'] == 'admin' && b['role'] != 'admin') return -1;
      if (a['role'] != 'admin' && b['role'] == 'admin') return 1;
      return (b['joinedAt'] as int).compareTo(a['joinedAt'] as int);
    });
    
    if (mounted) {
      setState(() {
        _members = members;
        _totalMembers = members.length;
      });
    }
  }

  Future<void> _removeMember(String memberId) async {
    if (memberId == _currentUser!.uid) {
      _showSnackBar('You cannot remove yourself', isError: true);
      return;
    }
    
    try {
      // Fetch removed member's available minutes
      final minutesSnap = await _database
          .child('users')
          .child(memberId)
          .child('video_quota')
          .child('available_minutes')
          .get();
      final int memberMinutes = (minutesSnap.value is num) ? (minutesSnap.value as num).toInt() : 0;

      // Decrease organization's available_minutes by member's minutes (transaction)
      await _database
          .child('users')
          .child('users')
          .child(widget.organizationId)
          .child('organizations')
          .child('available_minutes')
          .runTransaction((currentValue) {
        final int current = (currentValue is num) ? currentValue.toInt() : 0;
        int next = current - memberMinutes;
        if (next < 0) next = 0;
        return Transaction.success(next);
      });

      // Remove from members
      await _database
          .child('users')
          .child('users')
          .child(widget.organizationId)
          .child('organizations')
          .child('members')
          .child(memberId)
          .remove();
      
      // Also remove organization from user's profile
      await _database
          .child('users')
          .child(memberId)
          .child('organization')
          .remove();
      
      _showSnackBar('Member removed successfully', isError: false);
    } catch (e) {
      print('Error removing member: $e');
      _showSnackBar('Failed to remove member', isError: true);
    }
  }

  Future<void> _deleteOrganization() async {
    try {
      // Get all members first
      final membersSnapshot = await _database
          .child('users')
          .child('users')
          .child(widget.organizationId)
          .child('organizations')
          .child('members')
          .get();
      
      if (membersSnapshot.exists && membersSnapshot.value is Map) {
        final members = Map<String, dynamic>.from(membersSnapshot.value as Map<dynamic, dynamic>);
        
        // Remove organization from all users' profiles
        for (final memberId in members.keys) {
          await _database
              .child('users')
              .child(memberId as String)
              .child('organization')
              .remove();
        }
      }
      
      // Delete the entire organization
      await _database
          .child('users')
          .child('users')
          .child(widget.organizationId)
          .child('organizations')
          .remove();
      
      _showSnackBar('Organization deleted successfully', isError: false);
      
      // Navigate back to community page
      Navigator.pop(context);
    } catch (e) {
      print('Error deleting organization: $e');
      _showSnackBar('Failed to delete organization', isError: true);
    }
  }

  Future<void> _leaveOrganization() async {
    try {
      // Fetch current user's available minutes
      final minutesSnap = await _database
          .child('users')
          .child(_currentUser!.uid)
          .child('video_quota')
          .child('available_minutes')
          .get();
      final int userMinutes = (minutesSnap.value is num) ? (minutesSnap.value as num).toInt() : 0;

      // Decrease organization's available_minutes by user's minutes (transaction)
      await _database
          .child('users')
          .child('users')
          .child(widget.organizationId)
          .child('organizations')
          .child('available_minutes')
          .runTransaction((currentValue) {
        final int current = (currentValue is num) ? currentValue.toInt() : 0;
        int next = current - userMinutes;
        if (next < 0) next = 0;
        return Transaction.success(next);
      });

      // Remove from members
      await _database
          .child('users')
          .child('users')
          .child(widget.organizationId)
          .child('organizations')
          .child('members')
          .child(_currentUser!.uid)
          .remove();
      
      // Remove organization from user's profile
      await _database
          .child('users')
          .child(_currentUser!.uid)
          .child('organization')
          .remove();
      
      _showSnackBar('You have left the organization', isError: false);
      
      // Navigate back to community page
      Navigator.pop(context);
    } catch (e) {
      print('Error leaving organization: $e');
      _showSnackBar('Failed to leave organization', isError: true);
    }
  }

  String _generateNewCode() {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final random = math.Random();
    return List.generate(8, (index) => chars[random.nextInt(chars.length)]).join();
  }

  Future<void> _generateNewPassword() async {
    try {
      final newCode = _generateNewCode();
      
      // Update organization code
      await _database
          .child('users')
          .child('users')
          .child(widget.organizationId)
          .child('organizations')
          .child('code')
          .set(newCode);
      
      // Update code in all members' profiles
      final membersSnapshot = await _database
          .child('users')
          .child('users')
          .child(widget.organizationId)
          .child('organizations')
          .child('members')
          .get();
      
      if (membersSnapshot.exists && membersSnapshot.value is Map) {
        final members = Map<String, dynamic>.from(membersSnapshot.value as Map<dynamic, dynamic>);
        
        for (final memberId in members.keys) {
          await _database
              .child('users')
              .child(memberId as String)
              .child('organization')
              .child('code')
              .set(newCode);
        }
      }
      
      // Update local state so UI reflects new code immediately
      setState(() {
        _organizationData = {
          ...?_organizationData,
          'code': newCode,
        };
      });
      
      _showSnackBar('New organization code generated: $newCode', isError: false);
    } catch (e) {
      print('Error generating new password: $e');
      _showSnackBar('Failed to generate new password', isError: true);
    }
  }

  void _showRemoveMemberDialog(String memberName, String memberId) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.grey[900],
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Remove Member',
          style: TextStyle(color: Colors.white, fontFamily: 'Ethnocentric'),
        ),
        content: Text(
          'Are you sure you want to remove $memberName from the organization?',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _removeMember(memberId);
            },
            child: const Text('Remove', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  void _showDeleteOrganizationDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.grey[900],
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Delete Organization',
          style: TextStyle(color: Colors.red, fontFamily: 'Ethnocentric'),
        ),
        content: const Text(
          'Are you sure you want to delete this organization? This action cannot be undone.',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _deleteOrganization();
            },
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  void _showLeaveOrganizationDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.grey[900],
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Leave Organization',
          style: TextStyle(color: Color(0xFF667eea), fontFamily: 'Ethnocentric'),
        ),
        content: const Text(
          'Are you sure you want to leave this organization?',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _leaveOrganization();
            },
            child: const Text('Leave', style: TextStyle(color: Color(0xFF667eea))),
          ),
        ],
      ),
    );
  }

  void _showGeneratePasswordDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.grey[900],
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Generate New Password',
          style: TextStyle(color: Colors.blue, fontFamily: 'Ethnocentric'),
        ),
        content: const Text(
          'This will generate a new organization code. The old code will no longer work.',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _generateNewPassword();
            },
            child: const Text('Generate', style: TextStyle(color: Colors.blue)),
          ),
        ],
      ),
    );
  }

  void _toggleDescription() {
    setState(() {
      _isDescriptionExpanded = !_isDescriptionExpanded;
    });
    
    if (_isDescriptionExpanded) {
      _expandController.forward();
    } else {
      _expandController.reverse();
    }
  }

  Future<void> _copyToClipboard(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    _showSnackBar('Code copied to clipboard!', isError: false);
  }

  Widget _buildExpandableDescription() {
    final description = _organizationData!['description'].toString();
    final shouldShowButton = description.length > 100;
    final displayText = _isDescriptionExpanded ? description : 
        (shouldShowButton ? '${description.substring(0, 100)}...' : description);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AnimatedBuilder(
          animation: _expandAnimation,
          builder: (context, child) {
            return SizeTransition(
              sizeFactor: _expandAnimation,
              child: Text(
                displayText,
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.white.withOpacity(0.8),
                  height: 1.4,
                ),
              ),
            );
          },
        ),
        if (shouldShowButton) ...[
          const SizedBox(height: 8),
          GestureDetector(
            onTap: _toggleDescription,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Colors.white.withOpacity(0.3),
                  width: 1,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _isDescriptionExpanded ? 'Show Less' : 'Show More',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.white.withOpacity(0.8),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(width: 4),
                  AnimatedRotation(
                    turns: _isDescriptionExpanded ? 0.5 : 0.0,
                    duration: const Duration(milliseconds: 300),
                    child: Icon(
                      Icons.keyboard_arrow_down,
                      color: Colors.white.withOpacity(0.8),
                      size: 16,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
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

  @override
  void dispose() {
    _fadeController.dispose();
    _slideController.dispose();
    _expandController.dispose();
    _minutesAnimationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    
    // Start minutes animation if not already animated
    if (!_hasAnimatedMinutes && _availableMinutes > 0) {
      _startMinutesAnimation();
    }
    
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
                  
                  // Organization Header
                  _buildOrganizationHeader(theme, isDark),
                  
                  const SizedBox(height: 32),
                  
                  // Available Minutes Wheel
                  _buildMinutesWheel(theme, isDark),
                  
                  const SizedBox(height: 16),

                  // Organization History Card
                  _buildHistoryCard(theme, isDark),

                  const SizedBox(height: 32),
                  
                  // Members List
                  _buildMembersList(theme, isDark),
                  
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
                  widget.organizationName,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    letterSpacing: 0.5,
                    fontFamily: 'Ethnocentric',
                  ),
                ),
              ),
              if (widget.userRole == 'admin') ...[
                IconButton(
                  icon: const Icon(
                    Icons.vpn_key,
                    color: Colors.blue,
                    size: 24,
                  ),
                  onPressed: _showGeneratePasswordDialog,
                ),
                IconButton(
                  icon: const Icon(
                    Icons.delete_outline,
                    color: Colors.red,
                    size: 24,
                  ),
                  onPressed: _showDeleteOrganizationDialog,
                ),
              ] else
                IconButton(
                  icon: const Icon(
                    Icons.exit_to_app,
                    color: Color(0xFF667eea),
                    size: 24,
                  ),
                  onPressed: _showLeaveOrganizationDialog,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOrganizationHeader(ThemeData theme, bool isDark) {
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
                      Icons.business,
                      color: Colors.white,
                      size: 32,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ShaderMask(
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
                            widget.organizationName,
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                              fontSize: 14,
                              letterSpacing: -0.5,
                              fontFamily: 'Ethnocentric',
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Text(
                              'Code: ${_organizationData?['code'] ?? widget.organizationCode}',
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.white.withOpacity(0.7),
                                fontFamily: 'monospace',
                              ),
                            ),
                            const SizedBox(width: 8),
                            GestureDetector(
                              onTap: () => _copyToClipboard(_organizationData?['code'] ?? widget.organizationCode),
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
                      ],
                    ),
                  ),
                ],
              ),
              if (_organizationData?['description'] != null && _organizationData!['description'].toString().isNotEmpty) ...[
                const SizedBox(height: 16),
                _buildExpandableDescription(),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMembersCountCard(ThemeData theme, bool isDark) {
    return FadeTransition(
      opacity: _fadeAnimation,
      child: SlideTransition(
        position: _slideAnimation,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.08),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: Colors.purple.withOpacity(0.3),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.purple.withOpacity(0.15),
                blurRadius: 20,
                spreadRadius: 6,
              ),
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 4,
                offset: const Offset(0, 1),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF667eea), Color(0xFF764ba2)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.people,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Total Members',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.white.withOpacity(0.7),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$_totalMembers',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        fontFamily: 'Ethnocentric',
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF667eea), Color(0xFF764ba2)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  widget.userRole.toUpperCase(),
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMembersList(ThemeData theme, bool isDark) {
    return FadeTransition(
      opacity: _fadeAnimation,
      child: SlideTransition(
        position: _slideAnimation,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Text(
                  'Members',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    fontFamily: 'Ethnocentric',
                    letterSpacing: 0.5,
                  ),
                ),
                if (widget.userRole == 'admin') ...[
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.red.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: Colors.red.withOpacity(0.3),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: const [
                        Icon(
                          Icons.admin_panel_settings,
                          color: Colors.red,
                          size: 12,
                        ),
                        SizedBox(width: 4),
                        Text(
                          'Admin Controls',
                          style: TextStyle(
                            color: Colors.red,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
            ],
          ),
          const SizedBox(height: 20),
          
          // Members Count Card
          _buildMembersCountCard(theme, isDark),
          
          const SizedBox(height: 20),
            if (_members.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(32),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(25),
                  border: Border.all(
                    color: Colors.purple.withOpacity(0.3),
                    width: 1.5,
                  ),
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.people_outline,
                      size: 48,
                      color: Colors.white.withOpacity(0.5),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'No members found',
                      style: TextStyle(
                        fontSize: 16,
                        color: Colors.white.withOpacity(0.7),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              )
            else
              ...List.generate(_members.length, (index) {
                final member = _members[index];
                return _buildMemberCard(member, theme, isDark);
              }),
          ],
        ),
      ),
    );
  }

  Widget _buildMemberCard(Map<String, dynamic> member, ThemeData theme, bool isDark) {
    final isCurrentUser = member['id'] == _currentUser!.uid;
    final isAdmin = member['role'] == 'admin';
    final joinDate = DateTime.fromMillisecondsSinceEpoch(member['joinedAt'] as int);
    
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.08),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: Colors.purple.withOpacity(0.3),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.purple.withOpacity(0.1),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF667eea).withOpacity(0.3),
                  blurRadius: 6,
                  spreadRadius: 0,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: ClipOval(
              child: member['profileImage'].toString().startsWith('http')
                  ? Image.network(
                      member['profileImage'],
                      width: 36,
                      height: 36,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return Image.asset(
                          'assets/profile.png',
                          width: 36,
                          height: 36,
                          fit: BoxFit.cover,
                        );
                      },
                    )
                  : Image.asset(
                      member['profileImage'],
                      width: 36,
                      height: 36,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return Image.asset(
                          'assets/profile.png',
                          width: 36,
                          height: 36,
                          fit: BoxFit.cover,
                        );
                      },
                    ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      member['name'],
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    if (isCurrentUser) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFF667eea).withOpacity(0.2),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          'You',
                          style: TextStyle(
                            fontSize: 8,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF667eea),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  member['email'],
                  style: TextStyle(
                    fontSize: 10,
                    color: Colors.white.withOpacity(0.6),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Joined ${_formatDate(joinDate)}',
                  style: TextStyle(
                    fontSize: 9,
                    color: Colors.white.withOpacity(0.5),
                  ),
                ),
              ],
            ),
          ),
          Column(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                decoration: BoxDecoration(
                  gradient: isAdmin
                      ? const LinearGradient(
                          colors: [Color(0xFF667eea), Color(0xFF764ba2)],
                        )
                      : null,
                  color: isAdmin ? null : Colors.grey.withOpacity(0.3),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  isAdmin ? 'ADMIN' : 'MEMBER',
                  style: const TextStyle(
                    fontSize: 8,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
              if (widget.userRole == 'admin' && !isCurrentUser) ...[
                const SizedBox(height: 6),
                GestureDetector(
                  onTap: () => _showRemoveMemberDialog(member['name'], member['id']),
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.red.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: Colors.red.withOpacity(0.3),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: const [
                        Icon(
                          Icons.person_remove,
                          color: Colors.red,
                          size: 12,
                        ),
                        SizedBox(width: 3),
                        Text(
                          'Expel',
                          style: TextStyle(
                            color: Colors.red,
                            fontSize: 8,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final difference = now.difference(date);
    
    if (difference.inDays == 0) {
      return 'today';
    } else if (difference.inDays == 1) {
      return 'yesterday';
    } else if (difference.inDays < 7) {
      return '${difference.inDays} days ago';
    } else if (difference.inDays < 30) {
      final weeks = (difference.inDays / 7).floor();
      return weeks == 1 ? '1 week ago' : '$weeks weeks ago';
    } else {
      final months = (difference.inDays / 30).floor();
      return months == 1 ? '1 month ago' : '$months months ago';
    }
  }

  Widget _buildMinutesWheel(ThemeData theme, bool isDark) {
    final double percentage = _availableMinutes > 0 ? 1.0 : 0.0;
    final double animatedPercentage = _availableMinutes > 0 ? 1.0 : 0.0;
    
    const List<Color> minutesGradient = [
      Color(0xFF667eea),
      Color(0xFF764ba2),
    ];
    
    return FadeTransition(
      opacity: _fadeAnimation,
      child: SlideTransition(
        position: _slideAnimation,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 24),
          decoration: BoxDecoration(
            color: isDark 
                ? Colors.white.withOpacity(0.15) 
                : Colors.white.withOpacity(0.25),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isDark 
                  ? Colors.white.withOpacity(0.2)
                  : Colors.white.withOpacity(0.4),
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: isDark 
                    ? Colors.black.withOpacity(0.4)
                    : Colors.black.withOpacity(0.15),
                blurRadius: isDark ? 25 : 20,
                spreadRadius: isDark ? 1 : 0,
                offset: const Offset(0, 10),
              ),
              BoxShadow(
                color: isDark 
                    ? Colors.white.withOpacity(0.1)
                    : Colors.white.withOpacity(0.6),
                blurRadius: 2,
                spreadRadius: -2,
                offset: const Offset(0, 2),
              ),
            ],
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: isDark 
                  ? [
                      Colors.white.withOpacity(0.2),
                      Colors.white.withOpacity(0.1),
                    ]
                  : [
                      Colors.white.withOpacity(0.3),
                      Colors.white.withOpacity(0.2),
                    ],
            ),
          ),
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 24),
              
              Center(
                child: Column(
                  children: [
                    Container(
                      width: 200,
                      height: 200,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: minutesGradient[0].withOpacity(0.15),
                            blurRadius: 20,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Container(
                            width: 200,
                            height: 200,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: theme.colorScheme.surfaceVariant,
                            ),
                          ),
                          SizedBox(
                            width: 200,
                            height: 200,
                            child: CustomPaint(
                              painter: GradientCircularProgressPainter(
                                progress: _minutesWheelProgress,
                                strokeWidth: 20,
                                backgroundColor: theme.colorScheme.surfaceVariant,
                                gradient: LinearGradient(
                                  colors: minutesGradient,
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  transform: GradientRotation(135 * 3.14159 / 180),
                                ),
                              ),
                            ),
                          ),
                          
                          Container(
                            width: 160,
                            height: 160,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: theme.cardColor,
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.grey.withOpacity(0.1),
                                  blurRadius: 5,
                                  spreadRadius: 1,
                                  offset: Offset(0, 1),
                                ),
                              ],
                            ),
                          ),
                          
                          Container(
                            width: 160,
                            height: 160,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: RadialGradient(
                                colors: [
                                  Colors.white,
                                  Colors.white.withOpacity(0.95),
                                ],
                                stops: const [0.7, 1.0],
                              ),
                            ),
                          ),
                          
                          Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              ShaderMask(
                                shaderCallback: (Rect bounds) {
                                  return LinearGradient(
                                    colors: minutesGradient,
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    transform: GradientRotation(135 * 3.14159 / 180),
                                  ).createShader(bounds);
                                },
                                child: Text(
                                  _displayedMinutes.toString(),
                                  style: TextStyle(
                                    fontSize: 48,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                    height: 0.9,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    
                    const SizedBox(height: 24),
                    
                    Container(
                      padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            minutesGradient[0].withOpacity(0.1),
                            minutesGradient[1].withOpacity(0.1),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          transform: GradientRotation(135 * 3.14159 / 180),
                        ),
                        borderRadius: BorderRadius.circular(30),
                      ),
                      child: ShaderMask(
                        shaderCallback: (Rect bounds) {
                          return LinearGradient(
                            colors: minutesGradient,
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            transform: GradientRotation(135 * 3.14159 / 180),
                          ).createShader(bounds);
                        },
                        child: Text(
                          'Total organization minutes',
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
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHistoryCard(ThemeData theme, bool isDark) {
    return FadeTransition(
      opacity: _fadeAnimation,
      child: SlideTransition(
        position: _slideAnimation,
        child: GestureDetector(
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => OrganizationHistoryPage(organizationId: widget.organizationId),
              ),
            );
          },
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.08),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: Colors.purple.withOpacity(0.3),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.purple.withOpacity(0.15),
                  blurRadius: 20,
                  spreadRadius: 6,
                ),
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 4,
                  offset: const Offset(0, 1),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF667eea), Color(0xFF764ba2)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.history,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ShaderMask(
                        shaderCallback: (Rect bounds) {
                          return const LinearGradient(
                            colors: [Color(0xFF667eea), Color(0xFF764ba2)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ).createShader(bounds);
                        },
                        child: const Text(
                          'Organization History',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                            fontFamily: 'Ethnocentric',
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'See all videos created by members',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.white.withOpacity(0.7),
                        ),
                      ),
                    ],
                  ),
                ),
                ShaderMask(
                  shaderCallback: (Rect bounds) {
                    return const LinearGradient(
                      colors: [Color(0xFF667eea), Color(0xFF764ba2)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ).createShader(bounds);
                  },
                  child: const Icon(
                    Icons.arrow_forward_ios,
                    color: Colors.white,
                    size: 16,
                  ),
                ),
              ],
            ),
          ),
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

// Custom painter for gradient circular progress indicator
class GradientCircularProgressPainter extends CustomPainter {
  final double progress;
  final double strokeWidth;
  final Color backgroundColor;
  final LinearGradient gradient;

  GradientCircularProgressPainter({
    required this.progress,
    required this.strokeWidth,
    required this.backgroundColor,
    required this.gradient,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - strokeWidth) / 2;

    // Draw background circle
    final backgroundPaint = Paint()
      ..color = backgroundColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, backgroundPaint);

    // Draw progress arc with gradient
    final progressPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    // Create gradient shader
    final rect = Rect.fromCircle(center: center, radius: radius);
    final shader = gradient.createShader(rect);
    progressPaint.shader = shader;

    // Draw the progress arc
    final sweepAngle = 2 * 3.14159 * progress;
    canvas.drawArc(
      rect,
      -3.14159 / 2, // Start from top
      sweepAngle,
      false,
      progressPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    return true;
  }
}
