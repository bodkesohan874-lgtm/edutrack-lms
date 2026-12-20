class Student {
  final String id;
  final String name;
  final String course;
  final String phone;
  final double totalFee;
  final double paidFee;
  final String parentPhone;

  Student({
    required this.id,
    required this.name,
    required this.course,
    required this.phone,
    required this.totalFee,
    required this.paidFee,
    required this.parentPhone,
  });

  factory Student.fromMap(Map<String, dynamic> map) {
    return Student(
      id: map['id']?.toString() ?? '',
      name: map['name'] ?? '',
      course: map['course'] ?? '',
      phone: map['phone'] ?? '',
      totalFee: (map['total_fee'] as num?)?.toDouble() ?? 0.0,
      paidFee: (map['paid_fee'] as num?)?.toDouble() ?? 0.0,
      parentPhone: map['parent_phone'] ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'course': course,
      'phone': phone,
      'total_fee': totalFee,
      'paid_fee': paidFee,
      'parent_phone': parentPhone,
    };
  }
}
