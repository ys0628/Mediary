class UserProfile {
  final int? birthYear;
  final bool isPregnant;

  UserProfile({this.birthYear, this.isPregnant = false});

  Map<String, dynamic> toMap() => {
        'id': 1, // 항상 한 명
        'birth_year': birthYear,
        'is_pregnant': isPregnant ? 1 : 0,
      };

  factory UserProfile.fromMap(Map<String, dynamic> m) => UserProfile(
        birthYear: m['birth_year'] as int?,
        isPregnant: (m['is_pregnant'] as int) == 1,
      );
}