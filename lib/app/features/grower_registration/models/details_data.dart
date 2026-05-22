/// Details data state model (placeholder for dynamic fields)
class DetailsData {
  final String notes;
  final bool agreedToTerms;

  const DetailsData({this.notes = '', this.agreedToTerms = false});

  DetailsData copyWith({String? notes, bool? agreedToTerms}) {
    return DetailsData(
      notes: notes ?? this.notes,
      agreedToTerms: agreedToTerms ?? this.agreedToTerms,
    );
  }

  bool get isValid => agreedToTerms;
}
