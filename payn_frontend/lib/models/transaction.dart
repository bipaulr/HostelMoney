class TransactionModel {
  final int? tid;
  final String from;
  final String to;
  final dynamic amount;
  final String? approved;

  TransactionModel({this.tid, required this.from, required this.to, required this.amount, this.approved});

  factory TransactionModel.fromJson(Map<String, dynamic> j) {
    return TransactionModel(
      tid: j['Tid'] is int ? j['Tid'] as int : (j['Tid'] is String ? int.tryParse(j['Tid']) : null),
      from: j['From']?.toString() ?? '',
      to: j['To']?.toString() ?? '',
      amount: j['Amount'],
      approved: j['Approved']?.toString(),
    );
  }
}
