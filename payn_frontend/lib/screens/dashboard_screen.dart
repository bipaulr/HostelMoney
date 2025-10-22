import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../models/transaction.dart';
import '../widgets/transaction_card.dart';
import 'pay_screen.dart';
import 'approvals_screen.dart';
import 'ledger_screen.dart';
import 'friends_screen.dart';

class DashboardScreen extends StatefulWidget {
  final String uid;
  final String passhash;

  const DashboardScreen({
    super.key,
    required this.uid,
    required this.passhash,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen>
    with TickerProviderStateMixin {
  List<TransactionModel> _incomingTransactions = [];
  List<TransactionModel> _outgoingTransactions = [];
  bool _isLoading = true;
  String? _error;
  List<Map<String, dynamic>> _userLedgersWithDebts = [];
  bool _isLoadingDebts = false;
  String _username = 'User'; // Store username from initialise
  
  late AnimationController _fadeController;
  late AnimationController _slideController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _slideController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );
    
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _fadeController, curve: Curves.easeInOut),
    );
    
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.3),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _slideController, curve: Curves.easeOutCubic));
    
    _loadData();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _slideController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    final response = await ApiService.initialise(widget.uid, widget.passhash);
    
    if (mounted) {
      if (response.isSuccess && response.data != null) {
        final data = response.data!;
        setState(() {
          _username = data['Uname'] ?? 'User'; // Store username
          _incomingTransactions = (data['Incoming'] as List?)
              ?.map((item) => TransactionModel.fromJson(item as Map<String, dynamic>))
              .toList() ?? [];
          _outgoingTransactions = (data['Outgoing'] as List?)
              ?.map((item) => TransactionModel.fromJson(item as Map<String, dynamic>))
              .toList() ?? [];
          _isLoading = false;
        });
        _fadeController.forward();
        _slideController.forward();
        _loadUserDebts();
      } else {
        setState(() {
          _error = response.error ?? 'Failed to load data';
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _loadUserDebts() async {
    print('🔍 Starting _loadUserDebts for user: ${widget.uid}');
    setState(() => _isLoadingDebts = true);
    
    try {
      // Get user's ledgers
      print('📊 Fetching user ledgers...');
      final ledgersResponse = await ApiService.getUserLedgers(widget.uid);
      print('📊 Ledgers response: isSuccess=${ledgersResponse.isSuccess}, data=${ledgersResponse.data}');
      
      if (!ledgersResponse.isSuccess || ledgersResponse.data == null) {
        print('❌ Failed to get ledgers or no data');
        setState(() => _isLoadingDebts = false);
        return;
      }

      final ledgers = ledgersResponse.data as List<dynamic>;
      print('✅ Found ${ledgers.length} ledgers');
      final List<Map<String, dynamic>> ledgersWithDebts = [];

      // For each ledger, get debt info
      for (var ledger in ledgers) {
        final ledgerId = ledger['LedgerID'].toString();
        final ledgerName = ledger['Name'] ?? 'Unknown';
        print('💰 Checking debts for ledger: $ledgerName (ID: $ledgerId)');
        
        final debtsResponse = await ApiService.getLedgerDebts(ledgerId);
        print('💰 Debts response: isSuccess=${debtsResponse.isSuccess}, debts count=${debtsResponse.data?.length ?? 0}');
        
        if (debtsResponse.isSuccess && debtsResponse.data != null) {
          final debts = debtsResponse.data as List<dynamic>;
          print('💰 Debts data: $debts');
          
          // Find current user's debt in this ledger
          final userDebt = debts.firstWhere(
            (d) => d['uid'].toString() == widget.uid.toString(),
            orElse: () => null,
          );

          if (userDebt != null) {
            final net = (userDebt['net'] as num?)?.toDouble() ?? 0.0;
            print('💰 User debt in $ledgerName: net=$net');
            
            // Only include if user owes money (negative balance)
            if (net < -0.01) {
              print('✅ User owes money in $ledgerName: \$${-net}');
              ledgersWithDebts.add({
                'ledger': ledger,
                'debt': userDebt,
                'amountOwed': -net, // Convert to positive for display
              });
            } else {
              print('⚪ User does not owe money in $ledgerName (net=$net)');
            }
          } else {
            print('⚠️ User not found in debts list for $ledgerName');
          }
        }
      }

      print('🎯 Final ledgers with debts: ${ledgersWithDebts.length}');
      setState(() {
        _userLedgersWithDebts = ledgersWithDebts;
        _isLoadingDebts = false;
      });
    } catch (e) {
      print('❌ Error loading user debts: $e');
      setState(() => _isLoadingDebts = false);
    }
  }

  Future<void> _refreshData() async {
    await _loadData();
  }

  void _navigateToPayWithLedger(String ledgerId, String ledgerName) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => PayScreen(
          uid: widget.uid,
          uname: _username,
          passhash: widget.passhash,
          initialLedgerId: ledgerId,
        ),
      ),
    ).then((_) => _refreshData());
  }

  void _navigateToPay() {
    Navigator.push(
      context,
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => PayScreen(
          uid: widget.uid,
          uname: 'User', // We'll need to get this from initialiseapp data
          passhash: widget.passhash,
        ),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return SlideTransition(
            position: animation.drive(
              Tween(begin: const Offset(1.0, 0.0), end: Offset.zero)
                  .chain(CurveTween(curve: Curves.easeInOut)),
            ),
            child: child,
          );
        },
      ),
    ).then((_) => _refreshData());
  }

  void _navigateToApprovals() {
    Navigator.push(
      context,
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => ApprovalsScreen(
          uid: widget.uid,
          passhash: widget.passhash,
        ),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return SlideTransition(
            position: animation.drive(
              Tween(begin: const Offset(1.0, 0.0), end: Offset.zero)
                  .chain(CurveTween(curve: Curves.easeInOut)),
            ),
            child: child,
          );
        },
      ),
    ).then((_) => _refreshData());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Welcome, ${widget.uid}'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _refreshData,
            tooltip: 'Refresh',
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: _logout,
            tooltip: 'Logout',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? _buildErrorWidget()
              : RefreshIndicator(
                  onRefresh: _refreshData,
                  child: FadeTransition(
                    opacity: _fadeAnimation,
                    child: SlideTransition(
                      position: _slideAnimation,
                      child: _buildContent(),
                    ),
                  ),
                ),
      bottomNavigationBar: _buildBottomNavigationBar(),
    );
  }

  void _logout() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Logout'),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context); // Close dialog
              Navigator.pushReplacementNamed(context, '/'); // Navigate to login
            },
            child: const Text('Logout'),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomNavigationBar() {
    return BottomNavigationBar(
      type: BottomNavigationBarType.fixed,
      currentIndex: 0,
      onTap: (index) {
        switch (index) {
          case 0:
            // Already on dashboard
            break;
          case 1:
            _navigateToLedgers();
            break;
          case 2:
            _navigateToFriends();
            break;
          case 3:
            _navigateToApprovals();
            break;
          case 4:
            _navigateToPay();
            break;
        }
      },
      items: const [
        BottomNavigationBarItem(
          icon: Icon(Icons.dashboard),
          label: 'Dashboard',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.account_balance_wallet),
          label: 'Ledgers',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.people),
          label: 'Friends',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.approval),
          label: 'Approvals',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.payment),
          label: 'Pay',
        ),
      ],
    );
  }

  Widget _buildErrorWidget() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.error_outline,
            size: 64,
            color: Theme.of(context).colorScheme.error,
          ),
          const SizedBox(height: 16),
          Text(
            _error!,
            style: Theme.of(context).textTheme.titleMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: _loadData,
            icon: const Icon(Icons.refresh),
            label: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  Widget _buildContent() {
    return CustomScrollView(
      slivers: [
        _buildHeader(),
        _buildDebtsOverview(),
        _buildIncomingSection(),
        _buildIncomingTransactions(),
        _buildOutgoingSection(),
        _buildOutgoingTransactions(),
        const SliverToBoxAdapter(child: SizedBox(height: 100)),
      ],
    );
  }

  Widget _buildHeader() {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24.0, 24.0, 24.0, 32.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Dashboard',
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Manage your transactions',
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDebtsOverview() {
    if (_isLoadingDebts) {
      return const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
          child: Center(
            child: CircularProgressIndicator(),
          ),
        ),
      );
    }

    if (_userLedgersWithDebts.isEmpty) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24.0, 0, 24.0, 24.0),
          child: Card(
            elevation: 2,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.green.withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.check_circle,
                      color: Colors.green,
                      size: 32,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'All Settled! 🎉',
                          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: Colors.green,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'You have no outstanding debts',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    // Calculate total debt
    final totalDebt = _userLedgersWithDebts.fold<double>(
      0.0,
      (sum, item) => sum + (item['amountOwed'] as double),
    );

    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24.0, 0, 24.0, 24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  color: Colors.orange,
                  size: 24,
                ),
                const SizedBox(width: 12),
                Text(
                  'Your Debts',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.orange.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '\$${totalDebt.toStringAsFixed(2)}',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: Colors.orange.shade700,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ...(_userLedgersWithDebts.map((item) => _buildDebtCard(item)).toList()),
          ],
        ),
      ),
    );
  }

  Widget _buildDebtCard(Map<String, dynamic> debtInfo) {
    final ledger = debtInfo['ledger'] as Map<String, dynamic>;
    final amountOwed = debtInfo['amountOwed'] as double;
    final ledgerId = ledger['LedgerID'].toString();
    final ledgerName = ledger['Name'] as String;

    return Card(
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: Colors.orange.withOpacity(0.3),
          width: 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.orange.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.account_balance_wallet,
                color: Colors.orange,
                size: 28,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    ledgerName,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'You owe \$${amountOwed.toStringAsFixed(2)}',
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: Colors.red.shade700,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            ElevatedButton.icon(
              onPressed: () => _navigateToPayWithLedger(ledgerId, ledgerName),
              icon: const Icon(Icons.payment, size: 18),
              label: const Text('Pay Now'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildIncomingSection() {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24.0, 0, 24.0, 20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.arrow_downward,
                  color: Colors.green,
                  size: 24,
                ),
                const SizedBox(width: 12),
                Text(
                  'Incoming Transactions',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(),
                Text(
                  '${_incomingTransactions.length}',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: Theme.of(context).colorScheme.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildOutgoingSection() {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24.0, 32.0, 24.0, 20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.arrow_upward,
                  color: Colors.red,
                  size: 24,
                ),
                const SizedBox(width: 12),
                Text(
                  'Outgoing Transactions',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(),
                Text(
                  '${_outgoingTransactions.length}',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: Theme.of(context).colorScheme.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildIncomingTransactions() {
    if (_incomingTransactions.isEmpty) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 12.0),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                children: [
                  Icon(
                    Icons.inbox_outlined,
                    size: 48,
                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.3),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'No incoming transactions',
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 24.0),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final transaction = _incomingTransactions[index];
            return Padding(
              padding: const EdgeInsets.only(bottom: 16.0),
              child: TransactionCard(
                transaction: transaction,
                isIncoming: true,
                onTap: transaction.approved == 'NA' 
                    ? () => _showApproveDialog(transaction)
                    : null,
              ),
            );
          },
          childCount: _incomingTransactions.length,
        ),
      ),
    );
  }

  Widget _buildOutgoingTransactions() {
    if (_outgoingTransactions.isEmpty) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 12.0),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                children: [
                  Icon(
                    Icons.inbox_outlined,
                    size: 48,
                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.3),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'No outgoing transactions',
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 24.0),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final transaction = _outgoingTransactions[index];
            return Padding(
              padding: const EdgeInsets.only(bottom: 16.0),
              child: TransactionCard(
                transaction: transaction,
                isIncoming: false,
              ),
            );
          },
          childCount: _outgoingTransactions.length,
        ),
      ),
    );
  }

  Future<void> _showApproveDialog(TransactionModel transaction) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Approve Transaction'),
        content: Text(
          'Approve payment of \$${transaction.amount.toStringAsFixed(2)} from ${transaction.from}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Approve'),
          ),
        ],
      ),
    );

    if (confirmed == true && transaction.tid != null) {
      await _approveTransaction(transaction.tid!);
    }
  }

  Future<void> _approveTransaction(int tid) async {
    try {
      final response = await ApiService.approve(tid);
      
      if (response.isSuccess) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Transaction approved successfully'),
            backgroundColor: Colors.green,
          ),
        );
        await _refreshData();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to approve: ${response.error ?? "Unknown error"}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _navigateToLedgers() {
    Navigator.push(
      context,
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => LedgerScreen(
          uid: widget.uid,
          passhash: widget.passhash,
        ),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return SlideTransition(
            position: animation.drive(
              Tween(begin: const Offset(1.0, 0.0), end: Offset.zero)
                  .chain(CurveTween(curve: Curves.easeInOut)),
            ),
            child: child,
          );
        },
      ),
    );
  }

  void _navigateToFriends() {
    Navigator.push(
      context,
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => FriendsScreen(
          uid: widget.uid,
          passhash: widget.passhash,
        ),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return SlideTransition(
            position: animation.drive(
              Tween(begin: const Offset(1.0, 0.0), end: Offset.zero)
                  .chain(CurveTween(curve: Curves.easeInOut)),
            ),
            child: child,
          );
        },
      ),
    );
    }
}
