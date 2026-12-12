import 'package:flutter_test/flutter_test.dart';
import 'package:rongyin_app/music/music_submission_page.dart';

void main() {
  test('music submission metadata survives a JSON round trip', () {
    final original = LocalMusicSubmission(
      id: 'music-001',
      title: '星海',
      artist: '绒音创作者',
      description: '一首原创作品',
      lyrics: '第一句歌词\n第二句歌词',
      rights: '原创',
      audioName: 'xinghai.mp3',
      audioLocation: '/private/rongyin/submission/music-001.mp3',
      audioStorageId: 'submission_music-001',
      audioSize: 2048,
      coverName: 'cover.png', coverLocation: '/private/cover.png', coverStorageId: 'cover-1', coverSize: 512,
      projectName: 'song.rongyin.json', projectLocation: '/private/song.json', projectStorageId: 'project-1', projectSize: 1024,
      updatedAt: 123456,
      status: MusicSubmissionStatus.pendingNetwork,
    );

    final restored = LocalMusicSubmission.fromJson(original.toJson());

    expect(restored.id, original.id);
    expect(restored.title, original.title);
    expect(restored.artist, original.artist);
    expect(restored.description, original.description);
    expect(restored.lyrics, original.lyrics);
    expect(restored.rights, original.rights);
    expect(restored.audioName, original.audioName);
    expect(restored.audioLocation, original.audioLocation);
    expect(restored.audioStorageId, original.audioStorageId);
    expect(restored.audioSize, original.audioSize);
    expect(restored.coverName, original.coverName);
    expect(restored.coverStorageId, original.coverStorageId);
    expect(restored.projectName, original.projectName);
    expect(restored.projectStorageId, original.projectStorageId);
    expect(restored.status, MusicSubmissionStatus.pendingNetwork);
  });

  test('creator-project-only local drafts can be represented without an audio file', () {
    final draft = LocalMusicSubmission(
      id: 'project-only-001', title: '绒音创作工程', artist: '', description: '', lyrics: '', rights: '原创',
      audioName: '', audioLocation: '', audioStorageId: '', audioSize: 0,
      projectName: 'rongyin-creator-project.rongyin.json', projectLocation: '/private/project.json', projectStorageId: 'project-001', projectSize: 512,
      updatedAt: 123, status: MusicSubmissionStatus.draft,
    );
    final restored = LocalMusicSubmission.fromJson(draft.toJson());
    expect(restored.audioName, isEmpty);
    expect(restored.audioStorageId, isEmpty);
    expect(restored.projectStorageId, 'project-001');
    expect(restored.status, MusicSubmissionStatus.draft);
  });

  test('older music submission records receive safe optional defaults', () {
    final restored = LocalMusicSubmission.fromJson({
      'id': 'legacy-001',
      'title': '旧作品',
      'audioLocation': '/private/legacy.mp3',
      'updatedAt': 1,
    });

    expect(restored.lyrics, isEmpty);
    expect(restored.coverName, isEmpty);
    expect(restored.projectName, isEmpty);
    expect(restored.artist, isEmpty);
    expect(restored.audioStorageId, 'submission_legacy-001');
    expect(restored.status, MusicSubmissionStatus.draft);
  });
}
