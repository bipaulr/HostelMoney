import 'package:flutter/material.dart';
import '../services/api_service.dart';

enum PaymentAction {
  recordExpense, // I paid for something the group should split
  settleDebt, // I'm paying someone back
}

enum SplitType {
  equal,  // Split equally among all members
  custom, // Custom amount per person
}

class PayScreen extends StatefulWidget {
  final String uid;
  final String uname;
  final String passhash;
  final String? initialLedgerId;

  const PayScreen({
    super.key,
    required this.uid,
    required this.uname,
    required this.passhash,
    this.initialLedgerId,
  });

  @override
  State<PayScreen> createState() => _PayScreenState();
}

class _PayScreenState extends State<PayScreen> {
  // Step 1: Action selection
  PaymentAction? _selectedAction;

  // Common fields
  List<dynamic> _ledgers = [];
  Map<String, dynamic>? _selectedLedger;
  List<dynamic> _selectedLedgerMembers = [];
  bool _isLoading = false;

  // Record Expense fields
  final _expenseAmountController = TextEditingController();
  final _expenseDescriptionController = TextEditingController();
  SplitType _splitType = SplitType.equal;
  Map<String, TextEditingController> _customAmountControllers = {};
  List<String> _selectedSplitMembers = []; // For custom split, which members to include

  // Settle Debt fields
  final _debtAmountController = TextEditingController();
  final _debtDescriptionController = TextEditingController();
  Map<String, dynamic>? _selectedRecipient;

  @override
  void initState() {
    super.initState();
    _loadLedgers();
  }

  @override
  void dispose() {
    _expenseAmountController.dispose();
    _expenseDescriptionController.dispose();
    _debtAmountController.dispose();
    _debtDescriptionController.dispose();
    // Dispose custom amount controllers
    for (var controller in _customAmountControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _loadLedgers() async {
    setState(() => _isLoading = true);
    try {
      final response = await ApiService.getUserLedgers(widget.uid);
      if (response.isSuccess && response.data != null) {
        final ledgers = response.data ?? [];

        Map<String, dynamic>? initialLedger;
        if (widget.initialLedgerId != null) {
          try {
            initialLedger = ledgers.firstWhere(
              (l) => l['LedgerID'].toString() == widget.initialLedgerId,
            );
          } catch (e) {
            print('⚠️ Initial ledger not found');
          }
        }

        setState(() {
          _ledgers = ledgers;
          _selectedLedger = initialLedger;
          _isLoading = false;
        });

        if (initialLedger != null) {
          await _loadLedgerMembers(initialLedger['LedgerID']);
        }
      } else {
        setState(() => _isLoading = false);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(response.error ?? 'Failed to load ledgers'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _loadLedgerMembers(dynamic ledgerId) async {
    try {
      final response = await ApiService.getLedgerMembers(ledgerId.toString());
      if (response.isSuccess && response.data != null) {
        final members = response.data ?? [];
        
        // Dispose old controllers
        for (var controller in _customAmountControllers.values) {
          controller.dispose();
        }
        
        // Create new controllers for each member
        _customAmountControllers.clear();
        _selectedSplitMembers.clear();
        
        for (var member in members) {
          final uid = member['Uid'].toString();
          _customAmountControllers[uid] = TextEditingController();
          _selectedSplitMembers.add(uid); // Select all by default
        }
        
        setState(() {
          _selectedLedgerMembers = members;
          _selectedRecipient = null;
        });
      }
    } catch (e) {
      print('Error loading members: $e');
    }
  }

  Future<void> _submitExpense() async {
    if (_selectedLedger == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select a ledger'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final amount = double.tryParse(_expenseAmountController.text);
    if (amount == null || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a valid amount'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (_expenseDescriptionController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a description'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    // Validate custom split amounts if custom split is selected
    if (_splitType == SplitType.custom) {
      double customSum = 0;
      for (var controller in _customAmountControllers.values) {
        customSum += double.tryParse(controller.text) ?? 0;
      }

      double difference = (customSum - amount).abs();
      if (difference >= 0.01) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Custom amounts don\'t match total! '
              'Sum: \$${customSum.toStringAsFixed(2)}, '
              'Total: \$${amount.toStringAsFixed(2)}'
            ),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }
    }

    setState(() => _isLoading = true);

    try {
      // Build description with split details
      String description = _expenseDescriptionController.text.trim();
      if (_splitType == SplitType.custom) {
        description += ' [Custom split: ';
        List<String> splitDetails = [];
        for (var member in _selectedLedgerMembers) {
          final uid = member['Uid'].toString();
          final uname = member['Uname'] ?? 'Unknown';
          final customAmount = double.tryParse(_customAmountControllers[uid]?.text ?? '0') ?? 0;
          if (customAmount > 0) {
            splitDetails.add('$uname \$${customAmount.toStringAsFixed(2)}');
          }
        }
        description += splitDetails.join(', ') + ']';
      }

      // Record expense: From = You, To = You (means you paid for the group)
      // The backend debt calculation will handle the split automatically
      final response = await ApiService.createPayment({
        'From': widget.uid,
        'To': widget.uid,
        'Amount': amount,
        'LedgerID': int.tryParse(_selectedLedger!['LedgerID'].toString()) ??
            _selectedLedger!['LedgerID'],
        'Description': description,
      });

      setState(() => _isLoading = false);

      if (mounted) {
        if (response.isSuccess) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('✅ Expense recorded successfully!'),
              backgroundColor: Colors.green,
            ),
          );
          Navigator.pop(context);
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(response.error ?? 'Failed to record expense'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _submitSettlement() async {
    if (_selectedLedger == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select a ledger'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (_selectedRecipient == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select who you\'re paying'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final amount = double.tryParse(_debtAmountController.text);
    if (amount == null || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a valid amount'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      // Settle debt: From = You, To = Other person
      final response = await ApiService.createPayment({
        'From': widget.uid,
        'To': _selectedRecipient!['Uid'].toString(),
        'Amount': amount,
        'LedgerID': int.tryParse(_selectedLedger!['LedgerID'].toString()) ??
            _selectedLedger!['LedgerID'],
        'Description': _debtDescriptionController.text.trim().isEmpty
            ? 'Payment to ${_selectedRecipient!['Uname']}'
            : _debtDescriptionController.text.trim(),
      });

      setState(() => _isLoading = false);

      if (mounted) {
        if (response.isSuccess) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('✅ Payment recorded successfully!'),
              backgroundColor: Colors.green,
            ),
          );
          Navigator.pop(context);
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(response.error ?? 'Failed to record payment'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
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
        title: Text(_selectedAction == null
            ? 'Make a Payment'
            : _selectedAction == PaymentAction.recordExpense
                ? 'Record Expense'
                : 'Settle Debt'),
      ),
      body: _isLoading && _ledgers.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : _selectedAction == null
              ? _buildActionSelection()
              : _selectedAction == PaymentAction.recordExpense
                  ? _buildRecordExpenseForm()
                  : _buildSettleDebtForm(),
    );
  }

  Widget _buildActionSelection() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'What would you like to do?',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 24),
          _buildActionCard(
            action: PaymentAction.recordExpense,
            icon: Icons.receipt_long,
            color: Colors.blue,
            title: 'I Paid for Something',
            description:
                'Record an expense you paid that should be split among the group',
            example: 'Example: "I paid \$120 for lunch"',
          ),
          const SizedBox(height: 16),
          _buildActionCard(
            action: PaymentAction.settleDebt,
            icon: Icons.payment,
            color: Colors.green,
            title: 'Settle Up with Someone',
            description: 'Pay back money you owe to a specific person',
            example: 'Example: "Paying Alice back \$40"',
          ),
        ],
      ),
    );
  }

  Widget _buildActionCard({
    required PaymentAction action,
    required IconData icon,
    required Color color,
    required String title,
    required String description,
    required String example,
  }) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: color.withOpacity(0.3), width: 2),
      ),
      child: InkWell(
        onTap: () {
          setState(() {
            _selectedAction = action;
          });
        },
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: color.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(icon, color: color, size: 32),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Text(
                      title,
                      style:
                          Theme.of(context).textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: color,
                              ),
                    ),
                  ),
                  Icon(Icons.arrow_forward_ios, color: color, size: 20),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                description,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.grey.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(Icons.lightbulb_outline,
                        size: 16, color: Colors.grey[600]),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        example,
                        style: TextStyle(
                          fontSize: 13,
                          fontStyle: FontStyle.italic,
                          color: Colors.grey[600],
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

  Widget _buildRecordExpenseForm() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Explanation card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.blue.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.blue.withOpacity(0.3)),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline, color: Colors.blue),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Record expenses you paid so others know what they owe you',
                    style: TextStyle(color: Colors.blue.shade700),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Ledger selection
          Text(
            'Which ledger?',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<Map<String, dynamic>>(
            value: _selectedLedger,
            decoration: InputDecoration(
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              prefixIcon: const Icon(Icons.account_balance_wallet),
            ),
            hint: const Text('Select a ledger'),
            items: _ledgers.map<DropdownMenuItem<Map<String, dynamic>>>((ledger) {
              return DropdownMenuItem<Map<String, dynamic>>(
                value: ledger as Map<String, dynamic>,
                child: Text(ledger['Name'] ?? 'Unknown'),
              );
            }).toList(),
            onChanged: (ledger) {
              setState(() {
                _selectedLedger = ledger;
              });
              if (ledger != null) {
                _loadLedgerMembers(ledger['LedgerID']);
              }
            },
          ),
          const SizedBox(height: 24),

          // Amount
          Text(
            'How much did you pay?',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _expenseAmountController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              prefixIcon: const Icon(Icons.attach_money),
              hintText: '0.00',
            ),
          ),
          const SizedBox(height: 24),

          // Description
          Text(
            'What was it for?',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _expenseDescriptionController,
            decoration: InputDecoration(
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              prefixIcon: const Icon(Icons.description),
              hintText: 'e.g., Lunch at restaurant',
            ),
          ),
          const SizedBox(height: 24),

          // Split Type Selection
          if (_selectedLedger != null && _selectedLedgerMembers.isNotEmpty) ...[
            Text(
              'How to split?',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: RadioListTile<SplitType>(
                    title: const Text('Equal Split'),
                    subtitle: const Text('Divide equally among all'),
                    value: SplitType.equal,
                    groupValue: _splitType,
                    onChanged: (value) {
                      setState(() {
                        _splitType = value!;
                      });
                    },
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(
                        color: _splitType == SplitType.equal
                            ? Colors.blue
                            : Colors.grey.shade300,
                        width: 2,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: RadioListTile<SplitType>(
                    title: const Text('Custom Split'),
                    subtitle: const Text('Set custom amounts'),
                    value: SplitType.custom,
                    groupValue: _splitType,
                    onChanged: (value) {
                      setState(() {
                        _splitType = value!;
                      });
                    },
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(
                        color: _splitType == SplitType.custom
                            ? Colors.blue
                            : Colors.grey.shade300,
                        width: 2,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
          ],

          // Split info - Equal
          if (_selectedLedger != null &&
              _selectedLedgerMembers.isNotEmpty &&
              _splitType == SplitType.equal)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.green.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '📊 Equal Split',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.green.shade700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Split equally among ${_selectedLedgerMembers.length} members',
                    style: TextStyle(color: Colors.green.shade700),
                  ),
                  if (_expenseAmountController.text.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        'Each person owes: \$${((double.tryParse(_expenseAmountController.text) ?? 0) / _selectedLedgerMembers.length).toStringAsFixed(2)}',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.green.shade900,
                        ),
                      ),
                    ),
                ],
              ),
            ),

          // Split info - Custom
          if (_selectedLedger != null &&
              _selectedLedgerMembers.isNotEmpty &&
              _splitType == SplitType.custom)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.orange.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.orange.withOpacity(0.3)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        '✏️ Custom Split',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.orange.shade700,
                        ),
                      ),
                      const Spacer(),
                      if (_expenseAmountController.text.isNotEmpty)
                        Text(
                          'Total: \$${_expenseAmountController.text}',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.orange.shade900,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Set how much each person owes:',
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.orange.shade700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ..._selectedLedgerMembers.map((member) {
                    final uid = member['Uid'].toString();
                    final uname = member['Uname'] ?? 'Unknown';
                    final isCurrentUser = uid == widget.uid.toString();

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: Text(
                              uname + (isCurrentUser ? ' (You)' : ''),
                              style: TextStyle(
                                fontWeight: isCurrentUser
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: _customAmountControllers[uid],
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              decoration: InputDecoration(
                                isDense: true,
                                prefixText: '\$',
                                hintText: '0.00',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                              ),
                              onChanged: (_) => setState(() {}),
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                  const SizedBox(height: 8),
                  if (_expenseAmountController.text.isNotEmpty)
                    _buildCustomSplitSummary(),
                ],
              ),
            ),
          const SizedBox(height: 32),

          // Submit button
          ElevatedButton(
            onPressed: _isLoading ? null : _submitExpense,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: _isLoading
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  )
                : const Text(
                    'Record Expense',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
          ),
          const SizedBox(height: 16),
          TextButton(
            onPressed: () {
              setState(() {
                _selectedAction = null;
                _expenseAmountController.clear();
                _expenseDescriptionController.clear();
              });
            },
            child: const Text('← Back to options'),
          ),
        ],
      ),
    );
  }

  Widget _buildCustomSplitSummary() {
    double totalAmount = double.tryParse(_expenseAmountController.text) ?? 0;
    double customSum = 0;

    for (var controller in _customAmountControllers.values) {
      customSum += double.tryParse(controller.text) ?? 0;
    }

    double difference = customSum - totalAmount;
    bool isValid = difference.abs() < 0.01; // Allow small rounding errors

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isValid
            ? Colors.green.withOpacity(0.1)
            : Colors.red.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isValid ? Colors.green : Colors.red,
          width: 2,
        ),
      ),
      child: Row(
        children: [
          Icon(
            isValid ? Icons.check_circle : Icons.warning,
            color: isValid ? Colors.green : Colors.red,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isValid ? 'Perfect! Amounts match' : 'Amounts don\'t match',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: isValid ? Colors.green.shade700 : Colors.red.shade700,
                  ),
                ),
                Text(
                  'Sum: \$${customSum.toStringAsFixed(2)} / Total: \$${totalAmount.toStringAsFixed(2)}',
                  style: TextStyle(
                    fontSize: 12,
                    color: isValid ? Colors.green.shade700 : Colors.red.shade700,
                  ),
                ),
                if (!isValid)
                  Text(
                    difference > 0
                        ? 'Over by \$${difference.toStringAsFixed(2)}'
                        : 'Short by \$${(-difference).toStringAsFixed(2)}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.red.shade700,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSettleDebtForm() {
    // Filter out yourself from recipients
    final recipients = _selectedLedgerMembers
        .where((m) => m['Uid'].toString() != widget.uid.toString())
        .toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Explanation card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.green.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.green.withOpacity(0.3)),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline, color: Colors.green),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Pay back money you owe to a specific person',
                    style: TextStyle(color: Colors.green.shade700),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Ledger selection
          Text(
            'Which ledger?',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<Map<String, dynamic>>(
            value: _selectedLedger,
            decoration: InputDecoration(
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              prefixIcon: const Icon(Icons.account_balance_wallet),
            ),
            hint: const Text('Select a ledger'),
            items: _ledgers.map<DropdownMenuItem<Map<String, dynamic>>>((ledger) {
              return DropdownMenuItem<Map<String, dynamic>>(
                value: ledger as Map<String, dynamic>,
                child: Text(ledger['Name'] ?? 'Unknown'),
              );
            }).toList(),
            onChanged: (ledger) {
              setState(() {
                _selectedLedger = ledger;
                _selectedRecipient = null;
              });
              if (ledger != null) {
                _loadLedgerMembers(ledger['LedgerID']);
              }
            },
          ),
          const SizedBox(height: 24),

          // Recipient selection
          Text(
            'Who are you paying?',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 8),
          if (recipients.isEmpty && _selectedLedger != null)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.orange.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'No other members in this ledger',
                style: TextStyle(color: Colors.orange.shade700),
              ),
            )
          else
            DropdownButtonFormField<Map<String, dynamic>>(
              value: _selectedRecipient,
              decoration: InputDecoration(
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                prefixIcon: const Icon(Icons.person),
              ),
              hint: const Text('Select a person'),
              items: recipients.map<DropdownMenuItem<Map<String, dynamic>>>((member) {
                return DropdownMenuItem<Map<String, dynamic>>(
                  value: member as Map<String, dynamic>,
                  child: Text(member['Uname'] ?? 'Unknown'),
                );
              }).toList(),
              onChanged: (member) {
                setState(() {
                  _selectedRecipient = member;
                });
              },
            ),
          const SizedBox(height: 24),

          // Amount
          Text(
            'How much are you paying?',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _debtAmountController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              prefixIcon: const Icon(Icons.attach_money),
              hintText: '0.00',
            ),
          ),
          const SizedBox(height: 24),

          // Optional description
          Text(
            'Note (optional)',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _debtDescriptionController,
            decoration: InputDecoration(
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              prefixIcon: const Icon(Icons.note),
              hintText: 'Optional note',
            ),
          ),
          const SizedBox(height: 32),

          // Submit button
          ElevatedButton(
            onPressed: _isLoading ? null : _submitSettlement,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: _isLoading
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  )
                : const Text(
                    'Send Payment',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
          ),
          const SizedBox(height: 16),
          TextButton(
            onPressed: () {
              setState(() {
                _selectedAction = null;
                _debtAmountController.clear();
                _debtDescriptionController.clear();
                _selectedRecipient = null;
              });
            },
            child: const Text('← Back to options'),
          ),
        ],
      ),
    );
  }
}
