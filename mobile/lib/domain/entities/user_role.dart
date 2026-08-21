enum UserRole {
  client('CLIENT'),
  provider('PROVIDER');

  const UserRole(this.wireValue);

  final String wireValue;

  static UserRole? fromWireValue(String? value) {
    for (final role in UserRole.values) {
      if (role.wireValue == value) return role;
    }
    return null;
  }
}
