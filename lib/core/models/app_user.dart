class AppUser {
  const AppUser({
    required this.id,
    required this.email,
    required this.name,
    this.phone,
    this.avatarUrl,
    this.role = 'owner',
    this.isPlatformAdmin = false,
    this.pendingCouponCode,
  });

  final String id;
  final String email;
  final String name;
  final String? phone;
  final String? avatarUrl;
  final String role;
  final bool isPlatformAdmin;
  final String? pendingCouponCode;

  AppUser copyWith({
    String? id,
    String? email,
    String? name,
    String? phone,
    String? avatarUrl,
    String? role,
    bool? isPlatformAdmin,
    String? pendingCouponCode,
  }) {
    return AppUser(
      id: id ?? this.id,
      email: email ?? this.email,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      role: role ?? this.role,
      isPlatformAdmin: isPlatformAdmin ?? this.isPlatformAdmin,
      pendingCouponCode: pendingCouponCode ?? this.pendingCouponCode,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'email': email,
        'name': name,
        'phone': phone,
        'avatar_url': avatarUrl,
        'role': role,
        'is_platform_admin': isPlatformAdmin,
        'pending_coupon_code': pendingCouponCode,
      };

  factory AppUser.fromMap(Map<String, dynamic> map) => AppUser(
        id: map['id'] as String? ?? map['user_id'] as String? ?? '',
        email: map['email'] as String? ?? '',
        name: map['name'] as String? ?? 'Usuário',
        phone: map['phone'] as String?,
        avatarUrl: map['avatar_url'] as String?,
        role: map['role'] as String? ?? 'owner',
        isPlatformAdmin: map['is_platform_admin'] as bool? ?? false,
        pendingCouponCode: map['pending_coupon_code'] as String?,
      );
}
