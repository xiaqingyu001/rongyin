import 'package:flutter_test/flutter_test.dart';
import 'package:rongyin_app/services/music_provider_contract.dart';

void main() {
  group('RongYinMusicProviderDescriptor', () {
    test('reports undeclared capabilities as unsupported', () {
      final provider = RongYinMusicProviderDescriptor(
        id: 'example',
        displayName: 'Example Music',
        capabilities: const [
          RongYinProviderCapabilityDeclaration(
            capability: RongYinProviderCapability.catalogSearch,
            state: RongYinProviderCapabilityState.serverConfigurationRequired,
          ),
        ],
      );

      expect(
        provider.capability(RongYinProviderCapability.catalogSearch).state,
        RongYinProviderCapabilityState.serverConfigurationRequired,
      );
      expect(
        provider.capability(RongYinProviderCapability.playback).state,
        RongYinProviderCapabilityState.unsupported,
      );
      expect(
        provider.capability(RongYinProviderCapability.playback).isAvailable,
        isFalse,
      );
    });

    test('rejects empty provider identity', () {
      expect(
        () => RongYinMusicProviderDescriptor(
          id: ' ',
          displayName: 'Provider',
          capabilities: const [],
        ),
        throwsArgumentError,
      );
    });
  });

  group('RongYinProviderTrackMetadata', () {
    test('normalizes artist metadata and accepts HTTPS artwork', () {
      final track = RongYinProviderTrackMetadata(
        providerId: 'example',
        providerTrackId: 'track-1',
        title: 'Example track',
        artists: const [' Artist A ', '', 'Artist B'],
        duration: const Duration(minutes: 3),
        artworkUri: Uri.parse('https://cdn.example.invalid/artwork.jpg'),
      );

      expect(track.artists, ['Artist A', 'Artist B']);
      expect(track.duration, const Duration(minutes: 3));
    });

    test('rejects non-HTTPS artwork', () {
      expect(
        () => RongYinProviderTrackMetadata(
          providerId: 'example',
          providerTrackId: 'track-1',
          title: 'Example track',
          artists: const [],
          artworkUri: Uri.parse('http://cdn.example.invalid/artwork.jpg'),
        ),
        throwsArgumentError,
      );
    });
  });

  group('RongYinPlaylistImportJob', () {
    test('validates job and reports terminal state', () {
      final job = RongYinPlaylistImportJob(
        id: 'job-1',
        providerId: 'example',
        sourceUri: Uri.parse('https://music.example.invalid/playlist/1'),
        state: RongYinPlaylistImportState.completed,
        createdAt: DateTime.utc(2027, 1, 2),
        updatedAt: DateTime.utc(2027, 1, 2, 0, 1),
        importedCount: 12,
        skippedCount: 2,
      );

      job.validate();
      expect(job.isTerminal, isTrue);
    });

    test('rejects timestamps before job creation and negative counts', () {
      final job = RongYinPlaylistImportJob(
        id: 'job-1',
        providerId: 'example',
        sourceUri: Uri.parse('https://music.example.invalid/playlist/1'),
        state: RongYinPlaylistImportState.running,
        createdAt: DateTime.utc(2027, 1, 2),
        updatedAt: DateTime.utc(2027, 1, 1),
        importedCount: -1,
      );

      expect(job.validate, throwsArgumentError);
    });
  });
}
