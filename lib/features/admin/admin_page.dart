import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../services/firebase/firebase_providers.dart';

final adminMembersProvider =
FutureProvider.autoDispose<Map<String, dynamic>>((ref) {
  return ref.watch(adminApiServiceProvider).getMembers();
});

class AdminPage extends ConsumerWidget {
  const AdminPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final membersAsync = ref.watch(adminMembersProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Fitness Land Admin'),
        actions: [
          IconButton(
            tooltip: 'Refresh members',
            onPressed: () => ref.invalidate(adminMembersProvider),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: membersAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(),
        ),
        error: (error, stackTrace) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.error_outline,
                  size: 48,
                  color: Colors.red,
                ),
                const SizedBox(height: 12),
                const Text(
                  'Could not load members',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  error.toString(),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () => ref.invalidate(adminMembersProvider),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Try again'),
                ),
              ],
            ),
          ),
        ),
        data: (result) {
          final rawMembers = result['members'];
          final members = rawMembers is List
              ? rawMembers.whereType<Map<String, dynamic>>().toList()
              : <Map<String, dynamic>>[];

          if (members.isEmpty) {
            return RefreshIndicator(
              onRefresh: () async => ref.invalidate(adminMembersProvider),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [
                  SizedBox(height: 140),
                  Icon(Icons.people_outline, size: 64),
                  SizedBox(height: 16),
                  Center(
                    child: Text(
                      'No members yet',
                      style: TextStyle(fontSize: 18),
                    ),
                  ),
                  SizedBox(height: 8),
                  Center(
                    child: Text('Members will appear here once added.'),
                  ),
                ],
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(adminMembersProvider),
            child: ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: members.length,
              separatorBuilder: (_, index) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final member = members[index];
                final name = member['fullName']?.toString() ?? 'Unknown';
                final membershipNumber =
                    member['membershipNumber']?.toString() ?? '';
                final phone = member['phoneNumber']?.toString() ?? '';
                final status = member['status']?.toString() ?? 'unknown';

                return Card(
                  child: ListTile(
                    leading: const CircleAvatar(
                      child: Icon(Icons.person_outline),
                    ),
                    title: Text(name),
                    subtitle: Text(
                      [
                        'Membership: $membershipNumber',
                        if (phone.isNotEmpty) 'Phone: $phone',
                        'Status: $status',
                      ].join('\n'),
                    ),
                    isThreeLine: true,
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}