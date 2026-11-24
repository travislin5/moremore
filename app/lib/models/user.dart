class AppUser {
  const AppUser({
    required this.id,
    required this.email,
    required this.displayName,
    required this.role,
    this.firstName,
    this.lastName,
    this.avatarUrl,
    this.phoneNumber,
  });

  factory AppUser.fromJson(Map<String, dynamic> json) {
    return AppUser(
      id: json['id'] as String? ?? '',
      email: json['email'] as String? ?? '',
      displayName: json['displayName'] as String? ?? '',
      firstName: json['firstName'] as String?,
      lastName: json['lastName'] as String?,
      role: json['role'] as String? ?? 'user',
      avatarUrl: json['avatarUrl'] as String?,
      phoneNumber: json['phoneNumber'] as String?,
    );
  }

  final String id;
  final String email;
  final String displayName;
  final String? firstName;
  final String? lastName;
  final String role;
  final String? avatarUrl;
  final String? phoneNumber;

  bool get isVendorAdmin => role == 'vendor_admin';

  bool get needsProfileCompletion =>
      !isVendorAdmin && (phoneNumber == null || phoneNumber!.trim().isEmpty);

  Map<String, dynamic> toJson() => {
        'id': id,
        'email': email,
        'displayName': displayName,
        'firstName': firstName,
        'lastName': lastName,
        'role': role,
        'avatarUrl': avatarUrl,
        'phoneNumber': phoneNumber,
      };
}
