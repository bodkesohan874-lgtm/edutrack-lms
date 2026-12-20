class Course {
  final int id;
  final String name;
  final double feeAmount;

  Course({required this.id, required this.name, required this.feeAmount});

  factory Course.fromMap(Map<String, dynamic> map) {
    return Course(
      id: map['id'] is int
          ? map['id']
          : int.tryParse(map['id'].toString()) ?? 0,
      name: (map['name'] ?? '').toString(),
      feeAmount: map['fee_amount'] is num
          ? (map['fee_amount'] as num).toDouble()
          : double.tryParse(map['fee_amount']?.toString() ?? '0') ?? 0.0,
    );
  }

  Map<String, dynamic> toMap() {
    return {'name': name, 'fee_amount': feeAmount};
  }
}
