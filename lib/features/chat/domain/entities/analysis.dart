import 'package:equatable/equatable.dart';

/// `risk_level` in `docs/analysis-schema.md`.
enum RiskLevel { safe, caution, danger }

/// `contract_language` in `docs/analysis-schema.md`; the analysis free text is
/// written in this language.
enum ContractLanguage { arabic, english }

/// `severity` of a flagged clause.
enum ClauseSeverity { low, medium, high }

/// `category` of a flagged clause.
enum ClauseCategory {
  payment,
  termination,
  penalty,
  liability,
  renewal,
  confidentiality,
  nonCompete,
  jurisdiction,
  hiddenFee,
  other,
}

/// `kind` of a key date.
enum KeyDateKind { renewal, notice, payment, end }

class Party extends Equatable {
  const Party({required this.role, required this.description});

  final String role;
  final String description;

  @override
  List<Object?> get props => [role, description];
}

/// `party_balance`: either balanced (`favoredIndex == null`) or favoring the
/// party at [favoredIndex] in the analysis's `parties` list.
class PartyBalance extends Equatable {
  const PartyBalance({required this.favoredIndex, required this.reason});

  final int? favoredIndex;
  final String reason;

  bool get isBalanced => favoredIndex == null;

  /// Role of the favored party, or null when balanced or out of range.
  String? favoredRole(List<Party> parties) {
    final index = favoredIndex;
    if (index == null || index < 0 || index >= parties.length) return null;
    return parties[index].role;
  }

  @override
  List<Object?> get props => [favoredIndex, reason];
}

/// The `risk` event's fields.
class AnalysisRisk extends Equatable {
  const AnalysisRisk({
    required this.contractTitle,
    required this.riskLevel,
    required this.summary,
    required this.parties,
    required this.partyBalance,
    this.contractLanguage,
  });

  final String contractTitle;
  final RiskLevel riskLevel;
  final String summary;
  final List<Party> parties;
  final PartyBalance partyBalance;

  /// Language the contract and the analysis free text are written in, when
  /// known. Null for old or incomplete data; callers detect content direction.
  final ContractLanguage? contractLanguage;

  /// Role of the favored party, or null when balanced.
  String? get favoredRole => partyBalance.favoredRole(parties);

  @override
  List<Object?> get props => [
    contractTitle,
    riskLevel,
    summary,
    parties,
    partyBalance,
    contractLanguage,
  ];
}

class FlaggedClause extends Equatable {
  const FlaggedClause({
    required this.title,
    required this.quote,
    required this.issue,
    required this.suggestion,
    required this.severity,
    required this.category,
  });

  final String title;
  final String quote;
  final String issue;
  final String suggestion;
  final ClauseSeverity severity;
  final ClauseCategory category;

  @override
  List<Object?> get props => [
    title,
    quote,
    issue,
    suggestion,
    severity,
    category,
  ];
}

class KeyDate extends Equatable {
  const KeyDate({required this.label, required this.date, required this.kind});

  final String label;

  /// `YYYY-MM-DD` from the schema.
  final String date;

  final KeyDateKind kind;

  @override
  List<Object?> get props => [label, date, kind];
}
