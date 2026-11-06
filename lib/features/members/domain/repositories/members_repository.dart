import '../entities/group_member.dart';
import '../entities/member_detail.dart';

/// Contract for accessing group members and member detail profiles.
abstract interface class MembersRepository {
  /// Fetches all members of the active savings group in roster order.
  Future<List<GroupMember>> getMembers();

  /// Fetches detailed profile and contribution history for the member identified by [memberId].
  ///
  /// Returns `null` if no member exists with the specified [memberId].
  Future<MemberDetail?> getMemberDetail(String memberId);
}
