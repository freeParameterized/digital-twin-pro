import 'package:uuid/uuid.dart';

class ToteItem {
  final String id;
  final String toteId;
  final String name;
  final String category;
  final int quantity;

  ToteItem({
    String? id,
    required this.toteId,
    required this.name,
    this.category = 'General',
    this.quantity = 1,
  }) : id = id ?? const Uuid().v4();

  Map<String, dynamic> toMap() => {
    'id': id,
    'toteId': toteId,
    'name': name,
    'category': category,
    'quantity': quantity,
  };

  factory ToteItem.fromMap(Map<String, dynamic> map) {
    return ToteItem(
      id: map['id'],
      toteId: map['toteId'],
      name: map['name'],
      category: map['category'],
      quantity: map['quantity'],
    );
  }
}
