import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/api_service.dart';
import '../models/transaction.dart';
import '../widgets/transaction_card.dart';

class ApprovalsScreen extends StatefulWidget {
  final String uid;
  final String passhash;

  const ApprovalsScreen({
    super.key,
    required this.uid,
    required this.passhash,
  });

  @override
  State<ApprovalsScreen> createState() => _ApprovalsScreenState();
}

class _ApprovalsScreenState extends State<ApprovalsScreen>
    with TickerProviderStateMixin {
  List<TransactionModel> _pendingTransactions = [];
  bool _isLoading = true;
  bool _isRefreshing = false;
  String? _error;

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
        final allTransactions = <TransactionModel>[];
        final seenTids = <int>{};  // Track seen transaction IDs to avoid duplicates
        
        // Combine incoming and outgoing transactions, removing duplicates
        if (data['Incoming'] != null) {
          for (var item in (data['Incoming'] as List)) {
            final transaction = TransactionModel.fromJson(item as Map<String, dynamic>);
            if (transaction.tid != null && !seenTids.contains(transaction.tid!)) {
              seenTids.add(transaction.tid!);
              allTransactions.add(transaction);
            }
          }
        }
        
        if (data['Outgoing'] != null) {
          for (var item in (data['Outgoing'] as List)) {
            final transaction = TransactionModel.fromJson(item as Map<String, dynamic>);
            if (transaction.tid != null && !seenTids.contains(transaction.tid!)) {
              seenTids.add(transaction.tid!);
              allTransactions.add(transaction);
            }
          }
        }
        
        // Filter pending transactions
        setState(() {
          _pendingTransactions = allTransactions
              .where((transaction) {
                final approved = transaction.approved;
                return approved == null || 
                       approved.toLowerCase() != 'true' && approved.toLowerCase() != '1';
              })
              .toList();
          _isLoading = false;
        });
        
        _fadeController.forward();
        _slideController.forward();
      } else {
        setState(() {
          _error = response.error ?? 'Failed to load data';
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _refreshData() async {
    setState(() => _isRefreshing = true);
    await _loadData();
    setState(() => _isRefreshing = false);
  }

  Future<void> _approveTransaction(TransactionModel transaction) async {
    if (transaction.tid == null) return;
    
    final response = await ApiService.approve(transaction.tid!);
    
    if (mounted) {
      if (response.isSuccess) {
        HapticFeedback.lightImpact();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Transaction approved successfully!'),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            backgroundColor: Colors.green,
          ),
        );
        
        // Remove the approved transaction from the list with animation
        setState(() {
          _pendingTransactions.removeWhere((t) => t.tid == transaction.tid);
        });
    } else {
        HapticFeedback.heavyImpact();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(response.error ?? 'Failed to approve transaction'),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pending Approvals'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _refreshData,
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
    if (_pendingTransactions.isEmpty) {
      return _buildEmptyState();
    }

    return CustomScrollView(
      slivers: [
        _buildHeader(),
        _buildTransactionsList(),
        const SliverToBoxAdapter(child: SizedBox(height: 20)),
      ],
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.check_circle_outline,
            size: 80,
            color: Theme.of(context).colorScheme.primary.withOpacity(0.6),
          ),
          const SizedBox(height: 24),
          Text(
            'No Pending Approvals',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'All transactions have been approved',
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.approval,
                  color: Theme.of(context).colorScheme.primary,
                  size: 24,
                ),
                const SizedBox(width: 8),
                Text(
                  'Pending Approvals',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primary.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${_pendingTransactions.length}',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: Theme.of(context).colorScheme.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Review and approve pending transactions',
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTransactionsList() {
    return SliverList(
      delegate: SliverChildBuilderDelegate(
        (context, index) {
          final transaction = _pendingTransactions[index];
          return AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            child: TransactionCard(
              key: ValueKey(transaction.tid),
              transaction: transaction,
              isIncoming: true,
              onTap: () => _showApprovalDialog(transaction),
            ),
          );
        },
        childCount: _pendingTransactions.length,
      ),
    );
  }

  void _showApprovalDialog(TransactionModel transaction) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Approve Transaction'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('From: ${transaction.from}'),
            Text('To: ${transaction.to}'),
            Text('Amount: ₹${transaction.amount}'),
            if (transaction.tid != null) Text('ID: ${transaction.tid}'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _approveTransaction(transaction);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
            ),
            child: const Text('Approve'),
          ),
        ],
      ),
    );
  }
}
