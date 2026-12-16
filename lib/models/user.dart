/// المستخدم كما يرجعه السيرفر في user
class User {
  final String id;
  final String email;
  final String fullName;
  final String companyName;
  final String role;
  final DateTime? createdAt;

  const User({
    required this.id,
    required this.email,
    required this.fullName,
    required this.companyName,
    required this.role,
    this.createdAt,
  });

  bool get isOwner => role == 'owner';
  bool get isAdmin => role == 'admin' || role == 'owner';

  String get initials {
    final parts = fullName.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return email.isNotEmpty ? email[0].toUpperCase() : '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first.substring(0, 1) + parts.last.substring(0, 1)).toUpperCase();
  }

  factory User.fromJson(Map<String, dynamic> j) => User(
        id: j['id']?.toString() ?? '',
        email: j['email']?.toString() ?? '',
        fullName: j['full_name']?.toString() ?? '',
        companyName: j['company_name']?.toString() ?? '',
        role: j['role']?.toString() ?? 'user',
        createdAt: DateTime.tryParse(j['created_at']?.toString() ?? ''),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'email': email,
        'full_name': fullName,
        'company_name': companyName,
        'role': role,
        'created_at': createdAt?.toIso8601String(),
      };
}

/// الاشتراك: plan_type = starter | professional | enterprise
///          status    = pending | active | ...
class Subscription {
  final String planType;
  final String status;
  final DateTime? expiresAt;

  const Subscription({required this.planType, required this.status, this.expiresAt});

  bool get isPending => status == 'pending';
  bool get isActive => status == 'active';

  factory Subscription.fromJson(Map<String, dynamic>? j) => Subscription(
        planType: j?['plan_type']?.toString() ?? 'starter',
        status: j?['status']?.toString() ?? 'pending',
        expiresAt: DateTime.tryParse(j?['expires_at']?.toString() ?? ''),
      );

  Map<String, dynamic> toJson() => {
        'plan_type': planType,
        'status': status,
        'expires_at': expiresAt?.toIso8601String(),
      };
}
