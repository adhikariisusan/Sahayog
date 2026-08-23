import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/domain/entities/bid.dart';
import 'package:sahayog_mobile/domain/entities/job.dart';
import 'package:sahayog_mobile/presentation/home/job_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/bid_providers.dart';

/// Any authenticated user can open this screen for any job — Buy mode isn't
/// filtered to "my jobs" — so a non-owner tapping Accept simply gets the
/// backend's 403 surfaced as an error message, same as everywhere else.
class JobBidsScreen extends ConsumerStatefulWidget {
  const JobBidsScreen({super.key, required this.job});

  final Job job;

  @override
  ConsumerState<JobBidsScreen> createState() => _JobBidsScreenState();
}

class _JobBidsScreenState extends ConsumerState<JobBidsScreen> {
  bool _isAccepting = false;
  String? _errorMessage;

  Future<void> _accept(Bid bid) async {
    setState(() {
      _isAccepting = true;
      _errorMessage = null;
    });

    try {
      await ref.read(bidRepositoryProvider).acceptBid(jobId: widget.job.id, bidId: bid.id);
      ref.invalidate(jobsProvider);
      ref.invalidate(jobBidsProvider(widget.job.id));
    } catch (error) {
      setState(() => _errorMessage = error.toString());
    } finally {
      if (mounted) setState(() => _isAccepting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bidsAsync = ref.watch(jobBidsProvider(widget.job.id));

    return Scaffold(
      appBar: AppBar(title: Text('Bids on ${widget.job.title}')),
      body: SafeArea(
        child: Column(
          children: [
            if (_errorMessage != null)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(_errorMessage!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ),
            Expanded(
              child: bidsAsync.when(
                data: (bids) => bids.isEmpty
                    ? const Center(child: Text('No bids yet.'))
                    : ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: bids.length,
                        separatorBuilder: (context, index) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final bid = bids[index];
                          return Card(
                            child: ListTile(
                              title: Text(bid.amount),
                              subtitle: Text(bid.status),
                              trailing: bid.status == 'PENDING'
                                  ? FilledButton(
                                      onPressed: _isAccepting ? null : () => _accept(bid),
                                      child: const Text('Accept'),
                                    )
                                  : null,
                            ),
                          );
                        },
                      ),
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, stackTrace) => Center(child: Text('Failed to load bids: $error')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
