import { avSession } from '@kit.AVSessionKit';
import { common, wantAgent, WantAgent } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { backgroundTaskManager } from '@kit.BackgroundTasksKit';
import { fileIo, picker } from '@kit.CoreFileKit';
import { audio } from '@kit.AudioKit';
import { media } from '@kit.MediaKit';

/**
 * Native HarmonyOS playback service.
 *
 * The selected file descriptor, AVPlayer, AVSession and background task are
 * deliberately held for the lifetime of the playback session. The picker URI
 * is temporary, so the file is opened immediately and its FD is retained.
 */
export class RongYinAudioService {
  private static instance: RongYinAudioService | undefined;
  private static lastPlaybackSyncAt: number = 0;

  static getInstance(context: common.UIAbilityContext): RongYinAudioService {
    if (!RongYinAudioService.instance) {
      RongYinAudioService.instance = new RongYinAudioService(context);
    }
    return RongYinAudioService.instance;
  }

  private context: common.UIAbilityContext;
  private player: media.AVPlayer | undefined;
  private audioFile: fileIo.File | undefined;
  private session: avSession.AVSession | undefined;
  private backgroundTaskActive: boolean = false;
  private currentTitle: string = '尚未选择歌曲';
  private playing: boolean = false;
  private interruptedBySystem: boolean = false;
  private currentPositionMs: number = 0;
  private durationMs: number = 0;
  onChange?: (playing: boolean, title: string, message: string) => void;
  onProgress?: (positionMs: number, durationMs: number) => void;

  constructor(context: common.UIAbilityContext) {
    this.context = context;
  }

  private notify(message: string): void {
    if (this.onChange) {
      this.onChange(this.playing, this.currentTitle, message);
    }
  }

  private async ensureSession(): Promise<void> {
    if (this.session) {
      return;
    }

    this.session = await avSession.createAVSession(this.context, 'RongYinMusic', 'audio');
    await this.session.activate();

    this.session.on('play', async () => {
      await this.play();
    });
    this.session.on('pause', async () => {
      await this.pause();
    });
    this.session.on('stop', async () => {
      await this.stop();
    });
    this.session.on('playNext', async () => {
      await this.playNext();
    });
    this.session.on('playPrevious', async () => {
      await this.playPrevious();
    });
  }

  private queueUris: string[] = [];
  private queueIndex: number = -1;
  private repeatMode: 'off' | 'all' | 'one' = 'off';

  setRepeatMode(mode: 'off' | 'all' | 'one'): void {
    this.repeatMode = mode;
    this.notify('循环模式：' + (mode === 'off' ? '关闭' : mode === 'all' ? '列表循环' : '单曲循环'));
  }

  async chooseAndPlay(): Promise<void> {
    try {
      const options = new picker.AudioSelectOptions();
      options.maxSelectNumber = 50;
      const audioPicker = new picker.AudioViewPicker(this.context);
      const uris: string[] = await audioPicker.select(options);
      if (uris.length === 0) {
        this.notify('未选择音频文件');
        return;
      }
      this.queueUris = uris;
      this.queueIndex = 0;
      await this.loadQueueTrack(this.queueIndex);
    } catch (error) {
      await this.releaseCurrentPlayer();
      const message = (error as BusinessError).message || '无法打开所选音频';
      this.notify('选歌失败：' + message);
    }
  }

  private async loadQueueTrack(index: number): Promise<void> {
    if (index < 0 || index >= this.queueUris.length) return;
    await this.releaseCurrentPlayer();
    this.queueIndex = index;
    const uri = this.queueUris[index];
    this.audioFile = fileIo.openSync(uri, fileIo.OpenMode.READ_ONLY);
    this.currentTitle = uri.substring(uri.lastIndexOf('/') + 1) || '本地音乐';
    this.currentTitle = this.currentTitle.replace(/%20/g, ' ');

    const player = await media.createAVPlayer();
    this.player = player;
    player.on('audioInterrupt', async (info: audio.InterruptEvent) => {
      if (this.player !== player) return;
      if (info.forceType === audio.InterruptForceType.INTERRUPT_FORCE) {
        if (info.hintType === audio.InterruptHint.INTERRUPT_HINT_PAUSE ||
            info.hintType === audio.InterruptHint.INTERRUPT_HINT_STOP) {
          this.interruptedBySystem = this.playing;
          this.playing = false;
          await this.cancelBackgroundTask();
          const nextState = info.hintType === audio.InterruptHint.INTERRUPT_HINT_STOP
            ? avSession.PlaybackState.PLAYBACK_STATE_STOP
            : avSession.PlaybackState.PLAYBACK_STATE_PAUSE;
          await this.publishPlaybackState(nextState);
          this.notify('系统音频焦点被占用，播放已按系统要求暂停');
        }
        return;
      }
      if (info.forceType === audio.InterruptForceType.INTERRUPT_SHARE &&
          info.hintType === audio.InterruptHint.INTERRUPT_HINT_RESUME &&
          this.interruptedBySystem) {
        this.interruptedBySystem = false;
        await this.play();
      }
    });
    player.on('timeUpdate', (time: number) => {
      if (this.player !== player) return;
      this.currentPositionMs = time;
      this.publishProgress();
      const now = Date.now();
      if (now - RongYinAudioService.lastPlaybackSyncAt >= 1000) {
        RongYinAudioService.lastPlaybackSyncAt = now;
        void this.publishPlaybackState(this.playing
          ? avSession.PlaybackState.PLAYBACK_STATE_PLAY
          : avSession.PlaybackState.PLAYBACK_STATE_PAUSE);
      }
    });
    player.on('durationUpdate', (duration: number) => {
      if (this.player !== player) return;
      this.durationMs = duration;
      this.publishProgress();
      void this.publishPlaybackState(this.playing
        ? avSession.PlaybackState.PLAYBACK_STATE_PLAY
        : avSession.PlaybackState.PLAYBACK_STATE_PAUSE);
    });
    player.on('seekDone', (time: number) => {
      if (this.player !== player) return;
      this.currentPositionMs = time;
      this.publishProgress();
      void this.publishPlaybackState(this.playing
        ? avSession.PlaybackState.PLAYBACK_STATE_PLAY
        : avSession.PlaybackState.PLAYBACK_STATE_PAUSE);
    });
    player.on('error', (error: BusinessError) => {
      if (this.player !== player) return;
      this.playing = false;
      void this.cancelBackgroundTask();
      void this.publishPlaybackState(avSession.PlaybackState.PLAYBACK_STATE_STOP);
      this.notify('播放器错误：' + error.message);
    });
    player.on('stateChange', (state: string) => {
      if (this.player !== player) return;
      if (state === 'completed') {
        if (this.repeatMode === 'one') {
          void this.loadQueueTrack(this.queueIndex).catch((error: BusinessError) => {
            this.playing = false;
            void this.cancelBackgroundTask();
            this.notify('单曲循环失败：' + (error.message || '未知错误'));
          });
        } else if (this.queueIndex + 1 < this.queueUris.length || this.repeatMode === 'all') {
          void this.playNext();
        } else {
          this.playing = false;
          void this.cancelBackgroundTask();
          void this.publishPlaybackState(avSession.PlaybackState.PLAYBACK_STATE_STOP);
          this.notify('播放队列已结束');
        }
      }
    });

    await new Promise<void>((resolve, reject) => {
      const onInitialized = (state: string): void => {
        if (state === 'initialized') {
          player.off('stateChange', onInitialized);
          player.off('error', onInitError);
          player.audioRendererInfo = {
            usage: audio.StreamUsage.STREAM_USAGE_MUSIC,
            rendererFlags: 0
          };
          resolve();
        }
      };
      const onInitError = (error: BusinessError): void => {
        player.off('error', onInitError);
        player.off('stateChange', onInitialized);
        reject(error);
      };
      player.on('stateChange', onInitialized);
      player.on('error', onInitError);
      player.url = 'fd://' + this.audioFile?.fd;
    });

    await player.prepare();
    await this.ensureSession();
    await this.session?.setAVMetadata({
      assetId: this.currentTitle,
      title: this.currentTitle,
      artist: '本地音乐'
    });
    await this.play();
  }

  async playNext(): Promise<void> {
    if (this.queueUris.length === 0) {
      this.notify('播放队列为空');
      return;
    }
    const nextIndex = this.queueIndex + 1 < this.queueUris.length
      ? this.queueIndex + 1
      : this.repeatMode === 'all' ? 0 : -1;
    if (nextIndex < 0) {
      this.playing = false;
      await this.cancelBackgroundTask();
      await this.publishPlaybackState(avSession.PlaybackState.PLAYBACK_STATE_STOP);
      this.notify('已到达播放队列末尾');
      return;
    }
    try {
      await this.loadQueueTrack(nextIndex);
    } catch (error) {
      this.notify('切换下一首失败：' + ((error as BusinessError).message || '未知错误'));
    }
  }

  async playPrevious(): Promise<void> {
    if (this.queueUris.length === 0) {
      this.notify('播放队列为空');
      return;
    }
    const previousIndex = this.queueIndex > 0
      ? this.queueIndex - 1
      : this.repeatMode === 'all' ? this.queueUris.length - 1 : -1;
    if (previousIndex < 0) {
      this.notify('已到达播放队列开头');
      return;
    }
    try {
      await this.loadQueueTrack(previousIndex);
    } catch (error) {
      this.notify('切换上一首失败：' + ((error as BusinessError).message || '未知错误'));
    }
  }

  async play(): Promise<void> {
    if (!this.player) {
      this.notify('请先选择本地音乐');
      return;
    }
    try {
      await this.ensureSession();
      await this.player.play();
      this.playing = true;
      await this.publishPlaybackState(avSession.PlaybackState.PLAYBACK_STATE_PLAY);
      try {
        await this.startBackgroundTask();
        this.notify('正在播放，后台播放任务已申请');
      } catch (error) {
        // Foreground playback remains available, but background continuity is
        // not guaranteed when the system rejects the continuous task.
        this.notify('正在播放；后台任务申请失败，退到后台可能暂停：' +
          ((error as BusinessError).message || '未知错误'));
      }
    } catch (error) {
      this.notify('播放失败：' + ((error as BusinessError).message || '未知错误'));
    }
  }

  async pause(): Promise<void> {
    if (!this.player) {
      return;
    }
    try {
      await this.player.pause();
      this.playing = false;
      await this.cancelBackgroundTask();
      await this.publishPlaybackState(avSession.PlaybackState.PLAYBACK_STATE_PAUSE);
      this.notify('已暂停');
    } catch (error) {
      this.notify('暂停失败：' + ((error as BusinessError).message || '未知错误'));
    }
  }

  async stop(): Promise<void> {
    if (this.player) {
      try {
        await this.player.stop();
        await this.player.reset();
        await this.prepareCurrentTrack();
      } catch (_) {
        // The player may already be idle or completed; keep stop best-effort.
      }
    }
    this.playing = false;
    this.interruptedBySystem = false;
    this.currentPositionMs = 0;
    this.publishProgress();
    await this.cancelBackgroundTask();
    await this.publishPlaybackState(avSession.PlaybackState.PLAYBACK_STATE_STOP);
    this.notify('已停止');
  }

  private async prepareCurrentTrack(): Promise<void> {
    const player = this.player;
    const audioFile = this.audioFile;
    if (!player || !audioFile) {
      return;
    }
    await new Promise<void>((resolve, reject) => {
      const onInitialized = (state: string): void => {
        if (state === 'initialized') {
          player.off('stateChange', onInitialized);
          player.off('error', onError);
          resolve();
        }
      };
      const onError = (error: BusinessError): void => {
        player.off('stateChange', onInitialized);
        player.off('error', onError);
        reject(error);
      };
      player.on('stateChange', onInitialized);
      player.on('error', onError);
      player.url = 'fd://' + audioFile.fd;
    });
    await player.prepare();
  }

  private async publishPlaybackState(state: avSession.PlaybackState): Promise<void> {
    if (this.session) {
      try {
        await this.session.setAVPlaybackState({
          state,
          isFavorite: false,
          position: { elapsedTime: this.currentPositionMs, updateTime: Date.now() },
          duration: this.durationMs,
          speed: this.playing ? 1.0 : 0.0
        });
      } catch (error) {
        this.notify('系统媒体状态同步失败：' + ((error as BusinessError).message || '未知错误'));
      }
    }
  }

  private async startBackgroundTask(): Promise<void> {
    if (this.backgroundTaskActive) {
      return;
    }
    const info: wantAgent.WantAgentInfo = {
      wants: [{
        bundleName: 'org.rongyin.app',
        abilityName: 'EntryAbility'
      }],
      actionType: wantAgent.OperationType.START_ABILITY,
      requestCode: 0
    };
    const agent: WantAgent = await wantAgent.getWantAgent(info);
    await backgroundTaskManager.startBackgroundRunning(
      this.context,
      backgroundTaskManager.BackgroundMode.AUDIO_PLAYBACK,
      agent
    );
    this.backgroundTaskActive = true;
  }

  private async cancelBackgroundTask(): Promise<void> {
    if (!this.backgroundTaskActive) {
      return;
    }
    try {
      await backgroundTaskManager.stopBackgroundRunning(this.context);
    } finally {
      this.backgroundTaskActive = false;
    }
  }

  private async releaseCurrentPlayer(): Promise<void> {
    await this.cancelBackgroundTask();
    const player = this.player;
    // Detach first so late events from a releasing player cannot mutate the new track.
    this.player = undefined;
    if (player) {
      try {
        await player.stop();
      } catch (_) {
        // The player may already be idle or completed.
      }
      try {
        await player.release();
      } catch (_) {
        // Continue closing the retained file descriptor.
      }
    }
    if (this.audioFile) {
      try {
        fileIo.closeSync(this.audioFile);
      } catch (_) {
        // Ignore a descriptor that the platform has already closed.
      }
      this.audioFile = undefined;
    }
    this.playing = false;
    this.interruptedBySystem = false;
    this.currentPositionMs = 0;
    this.durationMs = 0;
    this.publishProgress();
  }

  private publishProgress(): void {
    if (this.onProgress) {
      this.onProgress(this.currentPositionMs, this.durationMs);
    }
  }

  async seekTo(positionMs: number): Promise<void> {
    if (!this.player || this.durationMs <= 0) {
      return;
    }
    const target = Math.max(0, Math.min(positionMs, this.durationMs));
    try {
      await this.player.seek(target, media.SeekMode.SEEK_PREV_SYNC);
    } catch (error) {
      this.notify('调整播放进度失败：' + ((error as BusinessError).message || '未知错误'));
    }
  }
}
