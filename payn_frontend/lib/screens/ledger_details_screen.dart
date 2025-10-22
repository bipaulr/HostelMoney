import 'package:flutter/material.dart';
import '../services/api_service.dart';

class LedgerDetailsScreen extends StatefulWidget {
  final Map<String, dynamic> ledger;
  final String uid;
  final String passhash;

  const LedgerDetailsScreen({
    super.key,
    required this.ledger,
    required this.uid,
    required this.passhash,
  });

  @override
  State<LedgerDetailsScreen> createState() => _LedgerDetailsScreenState();
}

class _LedgerDetailsScreenState extends State<LedgerDetailsScreen> {
  List<dynamic> _members = [];
  List<dynamic> _friends = [];
  bool _isLoading = true;
  bool _isUserAdmin = false;
  String? _error;
  List<dynamic> _transactions = [];
  bool _isLoadingTransactions = false;
  String? _filterApproved;
  String? _filterResolved;
  List<dynamic> _debts = [];
  bool _isLoadingDebts = false;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      // Load ledger members
      final membersResponse = await ApiService.getLedgerMembers(
        widget.ledger['LedgerID'].toString(),
      );
      print('👥 Ledger Members Response: isSuccess=${membersResponse.isSuccess}, data=${membersResponse.data}');

      // Load friends list
      final friendsResponse = await ApiService.getFriends(widget.uid);
      print('👫 Friends Response: isSuccess=${friendsResponse.isSuccess}, data=${friendsResponse.data}');

      if (membersResponse.isSuccess && friendsResponse.isSuccess) {
        _members = membersResponse.data ?? [];
        _friends = friendsResponse.data ?? [];

        print('✅ Loaded ${_members.length} members and ${_friends.length} friends');

        // Check if current user is admin or creator
        final creatorUid = widget.ledger['Creator'].toString();
        _isUserAdmin = creatorUid == widget.uid.toString() || _members.any((member) =>
            member['Uid'].toString() == widget.uid.toString() && member['Role'] == 'admin');

        print('🔐 User admin status: $_isUserAdmin (creator: $creatorUid, current: ${widget.uid})');

        setState(() {
          _isLoading = false;
        });
        // load transactions in background
        _loadTransactions();
        _loadDebts();
      } else {
        setState(() {
          _error = membersResponse.error ?? friendsResponse.error ?? 'Failed to load data';
          _isLoading = false;
        });
        print('❌ Failed to load data: $_error');
      }
    } catch (e) {
      setState(() {
        _error = 'Error: $e';
        _isLoading = false;
      });
      print('💥 Error loading data: $e');
    }
  }

  Future<void> _loadTransactions() async {
    setState(() {
      _isLoadingTransactions = true;
    });
    try {
      final resp = await ApiService.getLedgerTransactions(
        widget.ledger['LedgerID'].toString(),
        approved: _filterApproved,
        resolved: _filterResolved,
      );
      print('📜 Ledger transactions response: isSuccess=${resp.isSuccess}, count=${resp.data?.length ?? 0}');
      if (resp.isSuccess) {
        setState(() {
          _transactions = resp.data ?? [];
          _isLoadingTransactions = false;
        });
      } else {
        setState(() {
          _isLoadingTransactions = false;
        });
      }
    } catch (e) {
      setState(() {
        _isLoadingTransactions = false;
      });
    }
  }

  Future<void> _loadDebts() async {
    setState(() {
      _isLoadingDebts = true;
    });
    try {
      final resp = await ApiService.getLedgerDebts(widget.ledger['LedgerID'].toString());
      print('💰 Ledger debts response: isSuccess=${resp.isSuccess}, count=${resp.data?.length ?? 0}');
      if (resp.isSuccess) {
        setState(() {
          _debts = resp.data ?? [];
          _isLoadingDebts = false;
        });
      } else {
        setState(() {
          _isLoadingDebts = false;
        });
      }
    } catch (e) {
      setState(() {
        _isLoadingDebts = false;
      });
    }
  }

  Future<void> _showSettleDebtDialog(double amountOwed) async {
    final amountController = TextEditingController(text: amountOwed.toStringAsFixed(2));

    return showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.payment, color: Colors.orange),
            const SizedBox(width: 12),
            const Text('Settle Your Debt'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'You currently owe \$${amountOwed.toStringAsFixed(2)} to this ledger.',
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.orange.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '💡 How it works:',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.orange.shade700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Your payment will be automatically distributed to the people you owe based on their share of the total debt. The money pool will handle all calculations!',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: amountController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: 'Amount to Pay',
                prefixText: '\$',
                helperText: 'Max: \$${amountOwed.toStringAsFixed(2)}',
                border: const OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton.icon(
            onPressed: () async {
              final amount = double.tryParse(amountController.text);
              if (amount == null || amount <= 0) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Please enter a valid amount'),
                    backgroundColor: Colors.red,
                  ),
                );
                return;
              }

              if (amount > amountOwed + 0.01) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Amount cannot exceed debt of \$${amountOwed.toStringAsFixed(2)}'),
                    backgroundColor: Colors.red,
                  ),
                );
                return;
              }

              Navigator.pop(context);
              await _performSettlement(amount);
            },
            icon: const Icon(Icons.check),
            label: const Text('Settle'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.orange,
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _performSettlement(double amount) async {
    // Show loading dialog
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(
        child: Card(
          child: Padding(
            padding: EdgeInsets.all(24.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 16),
                Text('Processing settlement...'),
              ],
            ),
          ),
        ),
      ),
    );

    try {
      final response = await ApiService.settleLedgerDebt(
        ledgerId: widget.ledger['LedgerID'].toString(),
        userId: widget.uid.toString(),
        amount: amount,
      );

      if (!mounted) return;
      Navigator.pop(context); // Close loading dialog

      if (response.isSuccess && response.data != null) {
        final data = response.data!;
        final settlements = data['settlements'] as List<dynamic>;
        final totalSettled = data['totalSettled'];
        final remainingDebt = data['remainingDebt'];

        // Reload debts and transactions
        await _loadDebts();
        await _loadTransactions();

        // Show success dialog with settlement breakdown
        if (mounted) {
          showDialog(
            context: context,
            builder: (context) => AlertDialog(
              title: Row(
                children: [
                  Icon(Icons.check_circle, color: Colors.green),
                  const SizedBox(width: 12),
                  const Text('Settlement Successful!'),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Your payment of \$${totalSettled.toStringAsFixed(2)} has been distributed:',
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.green.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      children: settlements.map((s) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: [
                              Icon(Icons.arrow_forward, size: 16, color: Colors.green),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text('${s['toName']}'),
                              ),
                              Text(
                                '\$${s['amount'].toStringAsFixed(2)}',
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (remainingDebt > 0.01)
                    Text(
                      'Remaining debt: \$${remainingDebt.toStringAsFixed(2)}',
                      style: TextStyle(
                        color: Colors.orange.shade700,
                        fontWeight: FontWeight.w600,
                      ),
                    )
                  else
                    Text(
                      'All debts settled! 🎉',
                      style: TextStyle(
                        color: Colors.green,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                ],
              ),
              actions: [
                ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Done'),
                ),
              ],
            ),
          );
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(response.error ?? 'Failed to settle debt'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context); // Close loading dialog
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _showAddMemberDialog() async {
    // Filter out friends who are already members
    final memberUids = _members.map((m) => m['Uid'].toString()).toSet();
    final availableFriends = _friends.where((friend) {
      final friendUid = friend['FriendUid']?.toString() ?? friend['Uid']?.toString();
      return friendUid != null && !memberUids.contains(friendUid);
    }).toList();

    if (availableFriends.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('All your friends are already members of this ledger'),
        ),
      );
      return;
    }

    final selectedFriend = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add Member to Ledger'),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: availableFriends.length,
            itemBuilder: (context, index) {
              final friend = availableFriends[index];
              final friendUid = friend['FriendUid']?.toString() ?? friend['Uid']?.toString() ?? '';
              final friendName = friend['Uname']?.toString() ?? friendUid;
              
              return ListTile(
                leading: CircleAvatar(
                  child: Text(friendName[0].toUpperCase()),
                ),
                title: Text(friendName),
                subtitle: Text('ID: $friendUid'),
                onTap: () => Navigator.pop(context, friend),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );

    if (selectedFriend != null) {
      await _addMemberToLedger(selectedFriend);
    }
  }

  Future<void> _addMemberToLedger(Map<String, dynamic> friend) async {
    final friendUid = friend['FriendUid']?.toString() ?? friend['Uid']?.toString();
    
    if (friendUid == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Invalid friend data'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    try {
      // Show loading dialog
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(
          child: CircularProgressIndicator(),
        ),
      );

      final response = await ApiService.addLedgerMember(
        widget.ledger['LedgerID'].toString(),
        friendUid,
        requesterId: widget.uid,
      );

      // Close loading dialog
      Navigator.pop(context);

      if (response.isSuccess) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Member added successfully'),
            backgroundColor: Colors.green,
          ),
        );
        await _loadData();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to add member: ${response.error}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      // Close loading dialog if still open
      if (Navigator.canPop(context)) {
        Navigator.pop(context);
      }
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _removeMember(String memberUid) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove Member'),
        content: const Text('Are you sure you want to remove this member from the ledger?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
            ),
            child: const Text('Remove'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => const Center(
            child: CircularProgressIndicator(),
          ),
        );

        final response = await ApiService.removeLedgerMember(
          widget.ledger['LedgerID'].toString(),
          memberUid,
        );

        Navigator.pop(context);

        if (response.isSuccess) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Member removed successfully'),
              backgroundColor: Colors.green,
            ),
          );
          await _loadData();
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to remove member: ${response.error}'),
              backgroundColor: Colors.red,
            ),
          );
        }
      } catch (e) {
        if (Navigator.canPop(context)) {
          Navigator.pop(context);
        }
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.ledger['Name'] ?? 'Ledger Details'),
        actions: [
          if (_isUserAdmin)
            IconButton(
              icon: const Icon(Icons.person_add),
              onPressed: _showAddMemberDialog,
              tooltip: 'Add Member',
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? _buildErrorWidget()
              : RefreshIndicator(
                  onRefresh: _loadData,
                  child: _buildContent(),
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
    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildLedgerInfo(),
          const SizedBox(height: 32),
          _buildDebtsSection(),
          const SizedBox(height: 32),
          _buildMembersSection(),
          const SizedBox(height: 32),
          _buildTransactionsSection(),
        ],
      ),
    );
  }

  Widget _buildTransactionsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.history, color: Theme.of(context).colorScheme.primary, size: 28),
            const SizedBox(width: 12),
            Text('Transaction History', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
            const Spacer(),
            Text(
              '${_transactions.length}',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        // Filter chips
        Wrap(
          spacing: 8,
          children: [
            FilterChip(
              label: const Text('Approved'),
              selected: _filterApproved == 'A',
              onSelected: (selected) {
                setState(() {
                  _filterApproved = selected ? 'A' : null;
                });
                _loadTransactions();
              },
            ),
            FilterChip(
              label: const Text('Pending'),
              selected: _filterApproved == 'NA',
              onSelected: (selected) {
                setState(() {
                  _filterApproved = selected ? 'NA' : null;
                });
                _loadTransactions();
              },
            ),
            FilterChip(
              label: const Text('Rejected'),
              selected: _filterApproved == 'R',
              onSelected: (selected) {
                setState(() {
                  _filterApproved = selected ? 'R' : null;
                });
                _loadTransactions();
              },
            ),
            if (_filterApproved != null || _filterResolved != null)
              ActionChip(
                label: const Text('Clear filters'),
                onPressed: () {
                  setState(() {
                    _filterApproved = null;
                    _filterResolved = null;
                  });
                  _loadTransactions();
                },
              ),
          ],
        ),
        const SizedBox(height: 12),
        // Action buttons
        Row(
          children: [
            ElevatedButton.icon(
              onPressed: _transactions.isEmpty ? null : _exportTransactionsCsv,
              icon: const Icon(Icons.copy, size: 18),
              label: const Text('Copy CSV'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              ),
            ),
            const SizedBox(width: 8),
            ElevatedButton.icon(
              onPressed: _transactions.isEmpty ? null : _downloadTransactionsCsv,
              icon: const Icon(Icons.download, size: 18),
              label: const Text('Download CSV'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_isLoadingTransactions)
          const Card(child: Padding(padding: EdgeInsets.all(24.0), child: Center(child: CircularProgressIndicator())))
        else if (_transactions.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(children: [
                Icon(Icons.history_toggle_off, size: 48, color: Colors.grey[400]),
                const SizedBox(height: 8),
                Text('No transactions found', style: TextStyle(color: Colors.grey[600])),
              ]),
            ),
          )
        else
          Card(
            child: ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _transactions.length,
              separatorBuilder: (context, index) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final t = _transactions[index];
                final fromName = t['FromName'] ?? t['FromUid'] ?? 'Unknown';
                final toName = t['ToName'] ?? t['ToUid'] ?? 'Unknown';
                final amount = t['Amount']?.toString() ?? '0';
                final approved = t['Approved'] ?? '';
                final desc = t['Description'] ?? '';
                
                String statusText = '';
                Color? statusColor;
                if (approved == 'A') {
                  statusText = 'Approved';
                  statusColor = Colors.green;
                } else if (approved == 'NA') {
                  statusText = 'Pending';
                  statusColor = Colors.orange;
                } else if (approved == 'R') {
                  statusText = 'Rejected';
                  statusColor = Colors.red;
                }
                
                return ListTile(
                  leading: CircleAvatar(
                    backgroundColor: Theme.of(context).colorScheme.primaryContainer,
                    child: Text(
                      (t['Tid']?.toString() ?? '?'),
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).colorScheme.onPrimaryContainer,
                      ),
                    ),
                  ),
                  title: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '$fromName → $toName',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      Text(
                        '\$$amount',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (desc.isNotEmpty) Text(desc.toString()),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          if (statusText.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: statusColor?.withOpacity(0.2),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                statusText,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: statusColor,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          const SizedBox(width: 8),
                          if (t['created_at'] != null)
                            Text(
                              t['created_at'].toString().split('.')[0],
                              style: TextStyle(fontSize: 11, color: Colors.grey[600]),
                            ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
      ],
    );
  }

  void _exportTransactionsCsv() {
    // Build CSV string
    final headers = ['Tid','FromUid','FromName','ToUid','ToName','Amount','Approved','Resolved','LedgerID','Description','created_at'];
    final rows = _transactions.map((t) => headers.map((h) => '"${(t[h] ?? '').toString().replaceAll('"', '""')}"').join(',')).toList();
    final csv = '${headers.join(',')}\n${rows.join('\n')}';

    // Copy to clipboard (mobile & web) and also show dialog with CSV preview
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Export CSV'),
        content: SingleChildScrollView(child: SelectableText(csv)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
        ],
      ),
    );
  }

  Widget _buildLedgerInfo() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Ledger Information',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 16),
            _buildInfoRow('Name', widget.ledger['Name']?.toString() ?? 'N/A'),
            const SizedBox(height: 12),
            _buildInfoRow('Description', widget.ledger['Description']?.toString() ?? 'No description'),
            const SizedBox(height: 12),
            _buildInfoRow('Creator', widget.ledger['Creator']?.toString() ?? 'Unknown'),
            const SizedBox(height: 12),
            _buildInfoRow('Money Pool', '\$${widget.ledger['Moneypool']?.toString() ?? '0.00'}'),
            const SizedBox(height: 12),
            if (_isUserAdmin)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.admin_panel_settings,
                      size: 16,
                      color: Theme.of(context).colorScheme.onPrimaryContainer,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'You are an admin',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onPrimaryContainer,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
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

  Widget _buildInfoRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 100,
          child: Text(
            '$label:',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
                ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
      ],
    );
  }

  Widget _buildDebtsSection() {
    // Find current user's debt
    Map<String, dynamic>? currentUserDebt;
    if (_debts.isNotEmpty) {
      try {
        currentUserDebt = _debts.firstWhere(
          (d) => d['uid'].toString() == widget.uid.toString(),
        );
      } catch (e) {
        currentUserDebt = null;
      }
    }

    final double userOwesAmount;
    if (currentUserDebt != null) {
      final net = (currentUserDebt['net'] as num?)?.toDouble() ?? 0.0;
      userOwesAmount = net < 0 ? -net : 0.0;
    } else {
      userOwesAmount = 0.0;
    }
    
    final hasDebt = userOwesAmount > 0.01;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              Icons.account_balance,
              color: Theme.of(context).colorScheme.primary,
              size: 28,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Debt Tracking',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            if (hasDebt)
              ElevatedButton.icon(
                onPressed: () => _showSettleDebtDialog(userOwesAmount),
                icon: const Icon(Icons.payment, size: 18),
                label: const Text('Settle My Debt'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orange,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),
        if (_isLoadingDebts)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(32.0),
              child: Center(child: CircularProgressIndicator()),
            ),
          )
        else if (_debts.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(32.0),
              child: Column(
                children: [
                  Icon(
                    Icons.balance,
                    size: 48,
                    color: Colors.grey[400],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'No approved transactions yet',
                    style: TextStyle(color: Colors.grey[600]),
                  ),
                ],
              ),
            ),
          )
        else
          Card(
            child: Column(
              children: _debts.map((debt) {
                final uid = debt['uid']?.toString() ?? '';
                final uname = debt['uname']?.toString() ?? 'Unknown';
                final net = (debt['net'] as num?)?.toDouble() ?? 0.0;
                final owes = (debt['owes'] as num?)?.toDouble() ?? 0.0;
                final isOwed = (debt['isOwed'] as num?)?.toDouble() ?? 0.0;
                final isCurrentUser = uid == widget.uid.toString();

                Color statusColor;
                IconData statusIcon;
                String statusText;

                if (net > 0.01) {
                  // Owed money (in credit)
                  statusColor = Colors.green;
                  statusIcon = Icons.arrow_downward;
                  statusText = 'To receive';
                } else if (net < -0.01) {
                  // Owes money (in debt)
                  statusColor = Colors.red;
                  statusIcon = Icons.arrow_upward;
                  statusText = 'To pay';
                } else {
                  // Balanced
                  statusColor = Colors.grey;
                  statusIcon = Icons.check_circle;
                  statusText = 'Settled';
                }

                return Container(
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: Theme.of(context).dividerColor,
                        width: 1,
                      ),
                    ),
                    color: isCurrentUser
                        ? Theme.of(context).colorScheme.primaryContainer.withOpacity(0.3)
                        : null,
                  ),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: statusColor.withOpacity(0.2),
                      child: Icon(statusIcon, color: statusColor, size: 20),
                    ),
                    title: Row(
                      children: [
                        Expanded(
                          child: Text(
                            uname,
                            style: TextStyle(
                              fontWeight: isCurrentUser ? FontWeight.bold : FontWeight.w600,
                            ),
                          ),
                        ),
                        if (isCurrentUser)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.primary.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              'YOU',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                            ),
                          ),
                      ],
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Paid: \$${owes.toStringAsFixed(2)}',
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                'Received: \$${isOwed.toStringAsFixed(2)}',
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: statusColor.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                statusText,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: statusColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    trailing: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          net >= 0 ? '+\$${net.toStringAsFixed(2)}' : '-\$${(-net).toStringAsFixed(2)}',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: statusColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
      ],
    );
  }

  Widget _buildMembersSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              Icons.people,
              color: Theme.of(context).colorScheme.primary,
              size: 28,
            ),
            const SizedBox(width: 12),
            Text(
              'Members',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const Spacer(),
            Text(
              '${_members.length}',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: Theme.of(context).colorScheme.primary,
                    fontWeight: FontWeight.bold,
                  ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (_members.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(32.0),
              child: Center(
                child: Column(
                  children: [
                    Icon(
                      Icons.people_outline,
                      size: 48,
                      color: Theme.of(context).colorScheme.onSurface.withOpacity(0.3),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'No members yet',
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                          ),
                    ),
                  ],
                ),
              ),
            ),
          )
        else
          ..._members.map((member) => _buildMemberCard(member)).toList(),
      ],
    );
  }

  Widget _buildMemberCard(Map<String, dynamic> member) {
    final uid = member['Uid']?.toString() ?? '';
    final uname = member['Uname']?.toString() ?? uid;
    final role = member['Role']?.toString() ?? 'member';
    final isCreator = widget.ledger['Creator'].toString() == uid;
    final canRemove = _isUserAdmin && uid != widget.uid.toString() && !isCreator;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: isCreator
              ? Theme.of(context).colorScheme.primaryContainer
              : role == 'admin'
                  ? Theme.of(context).colorScheme.secondaryContainer
                  : Theme.of(context).colorScheme.surfaceContainerHighest,
          child: Icon(
            isCreator
                ? Icons.star
                : role == 'admin'
                    ? Icons.admin_panel_settings
                    : Icons.person,
            color: isCreator
                ? Theme.of(context).colorScheme.onPrimaryContainer
                : role == 'admin'
                    ? Theme.of(context).colorScheme.onSecondaryContainer
                    : Theme.of(context).colorScheme.onSurface,
          ),
        ),
        title: Text(
          uname,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          isCreator
              ? 'Creator'
              : role == 'admin'
                  ? 'Admin'
                  : 'Member',
        ),
        trailing: canRemove
            ? IconButton(
                icon: const Icon(Icons.remove_circle_outline),
                color: Theme.of(context).colorScheme.error,
                onPressed: () => _removeMember(uid),
                tooltip: 'Remove Member',
              )
            : null,
      ),
    );
  }

  void _downloadTransactionsCsv() {
    final url = ApiService.getLedgerTransactionsExportUrl(
      widget.ledger['LedgerID'].toString(),
      approved: _filterApproved,
      resolved: _filterResolved,
    );
    
    // Open download URL (works on web, mobile needs url_launcher)
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Download CSV'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Click the link below to download the CSV file:'),
            const SizedBox(height: 16),
            SelectableText(
              url,
              style: const TextStyle(
                color: Colors.blue,
                decoration: TextDecoration.underline,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'On web: Right-click and "Open in new tab"\nOn mobile: Copy and paste in browser',
              style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}
