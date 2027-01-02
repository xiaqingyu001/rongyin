import { common } from '@kit.AbilityKit';
import { RongYinAudioService } from '../service/RongYinAudioService';

@Entry
@Component
struct Index {
  @State private currentTrack: string = '尚未选择歌曲';
  @State private playbackMessage: string = '选择本地音频开始测试';
  @State private isPlaying: boolean = false;
  @State private positionMs: number = 0;
  @State private durationMs: number = 0;
  @State private repeatMode: 'off' | 'all' | 'one' = 'off';
  private audioService: RongYinAudioService | undefined;
  @State private isLightTheme: boolean = false;
  @State private showCreatorNotice: boolean = false;
  @State private showSplash: boolean = true;
  @State private splashOpacity: number = 1;

  private pageBackground(): string {
    return this.isLightTheme ? '#F5F6FA' : '#171923';
  }

  private panelBackground(): string {
    return this.isLightTheme ? '#FFFFFF' : '#242638';
  }

  private primaryText(): string {
    return this.isLightTheme ? '#171923' : '#F4F0FF';
  }

  private secondaryText(): string {
    return this.isLightTheme ? '#626779' : '#B8B5C7';
  }

  aboutToAppear(): void {
    // The native start window already supplies the matching brand background.
    // Show the full portrait artwork as soon as ArkUI is ready, then fade it
    // away gently instead of fading up from an empty screen.
    setTimeout((): void => {
      animateTo({ duration: 360, curve: Curve.EaseInOut }, () => {
        this.splashOpacity = 0;
      });
    }, 1250);
    setTimeout((): void => {
      this.showSplash = false;
    }, 1630);
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    // Reuse the ability-lifetime service if this page is recreated.
    this.audioService = RongYinAudioService.getInstance(context);
    this.audioService.onProgress = (positionMs: number, durationMs: number): void => {
      this.positionMs = positionMs;
      this.durationMs = durationMs;
    };
    this.audioService.onChange = (playing: boolean, title: string, message: string): void => {
      this.isPlaying = playing;
      this.currentTrack = title;
      this.playbackMessage = message;
    };
  }

  private async chooseLocalAudio(): Promise<void> {
    await this.audioService?.chooseAndPlay();
  }

  private async togglePlayback(): Promise<void> {
    if (this.isPlaying) {
      await this.audioService?.pause();
    } else {
      await this.audioService?.play();
    }
  }

  private async seekBy(offsetMs: number): Promise<void> {
    const target = Math.max(0, Math.min(this.positionMs + offsetMs, this.durationMs));
    await this.audioService?.seekTo(target);
  }

  private formatTime(valueMs: number): string {
    const totalSeconds = Math.max(0, Math.floor(valueMs / 1000));
    const minutes = Math.floor(totalSeconds / 60).toString().padStart(2, '0');
    const seconds = (totalSeconds % 60).toString().padStart(2, '0');
    return minutes + ':' + seconds;
  }

  private async stopPlayback(): Promise<void> {
    await this.audioService?.stop();
  }

  private async playNext(): Promise<void> {
    await this.audioService?.playNext();
  }

  private async playPrevious(): Promise<void> {
    await this.audioService?.playPrevious();
  }

  private cycleRepeatMode(): void {
    this.repeatMode = this.repeatMode === 'off' ? 'all' : this.repeatMode === 'all' ? 'one' : 'off';
    this.audioService?.setRepeatMode(this.repeatMode);
  }

  private repeatModeLabel(): string {
    return this.repeatMode === 'off' ? '循环：关闭' : this.repeatMode === 'all' ? '循环：列表' : '循环：单曲';
  }

  @Builder
  private pageTitle(title: string, subtitle: string) {
    Column({ space: 8 }) {
      Text(title)
        .fontSize(28)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.primaryText())
      Text(subtitle)
        .fontSize(14)
        .fontColor(this.secondaryText())
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
    .padding(20)
  }

  build() {
    Stack() {
      Column() {
      Row() {
        Text('🐾 绒音')
          .fontSize(24)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.primaryText())
        Blank()
        Text('HarmonyOS 原生测试版')
          .fontSize(11)
          .fontColor(this.isLightTheme ? '#6654B8' : '#B9A2FF')
        Button('创作工作站')
          .fontSize(11)
          .onClick(() => {
            this.showCreatorNotice = !this.showCreatorNotice;
          })
        Button(this.isLightTheme ? '深色' : '浅色')
          .fontSize(11)
          .onClick(() => {
            this.isLightTheme = !this.isLightTheme;
          })
      }
      .width('100%')
      .padding({ left: 20, right: 20, top: 18, bottom: 12 })

      if (this.showCreatorNotice) {
        Row() {
          Text('创作工作站入口已预留，完整制作工具将在后续 Beat 测试版本接入。')
            .fontSize(12)
            .fontColor(this.primaryText())
            .layoutWeight(1)
          Button('关闭')
            .fontSize(11)
            .onClick(() => {
              this.showCreatorNotice = false;
            })
        }
        .width('100%')
        .padding({ left: 20, right: 20, top: 8, bottom: 8 })
        .backgroundColor(this.panelBackground())
      }

      Tabs({ barPosition: BarPosition.End }) {
        TabContent() {
          Column({ space: 14 }) {
            this.pageTitle('让音乐被听见', '本地音乐播放与系统媒体会话测试')

            Column({ space: 10 }) {
              Text(this.currentTrack)
                .fontSize(18)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.primaryText())
                .maxLines(2)
              Text(this.playbackMessage)
                .fontSize(12)
                .fontColor(this.secondaryText())

              Row() {
                Text(this.formatTime(this.positionMs))
                  .fontSize(11)
                  .fontColor(this.secondaryText())
                Blank()
                Text(this.durationMs > 0 ? this.formatTime(this.durationMs) : '--:--')
                  .fontSize(11)
                  .fontColor(this.secondaryText())
              }
              .width('100%')
              Progress({ value: this.positionMs, total: Math.max(this.durationMs, 1), type: ProgressType.Linear })
                .width('100%')
                .color('#B9A2FF')

              Row({ space: 10 }) {
                Button('后退 10 秒')
                  .enabled(this.durationMs > 0)
                  .onClick(() => { this.seekBy(-10000); })
                Button('前进 10 秒')
                  .enabled(this.durationMs > 0)
                  .onClick(() => { this.seekBy(10000); })
              }
              .width('100%')
              .justifyContent(FlexAlign.Center)

              Row({ space: 10 }) {
                Button('上一首')
                  .enabled(this.currentTrack !== '尚未选择歌曲')
                  .onClick(() => { this.playPrevious(); })
                Button('下一首')
                  .enabled(this.currentTrack !== '尚未选择歌曲')
                  .onClick(() => { this.playNext(); })
              }
              .width('100%')
              .justifyContent(FlexAlign.Center)

              Row() {
                Button(this.repeatModeLabel())
                  .onClick(() => { this.cycleRepeatMode(); })
              }
              .width('100%')
              .justifyContent(FlexAlign.Center)

              Row({ space: 10 }) {
                Button('选择本地音乐')
                  .onClick(() => {
                    this.chooseLocalAudio();
                  })
                Button(this.isPlaying ? '暂停' : '播放')
                  .enabled(this.currentTrack !== '尚未选择歌曲')
                  .onClick(() => {
                    this.togglePlayback();
                  })
                Button('停止')
                  .enabled(this.currentTrack !== '尚未选择歌曲')
                  .onClick(() => {
                    this.stopPlayback();
                  })
              }
              .width('100%')
              .justifyContent(FlexAlign.Center)
            }
            .width('100%')
            .padding(18)
            .backgroundColor(this.panelBackground())
            .borderRadius(18)
            .margin({ left: 20, right: 20 })

            Text('提示：选择的音频仅在本机播放，不会自动上传或公开。')
              .fontSize(12)
              .fontColor(this.secondaryText())
              .width('100%')
              .padding({ left: 20, right: 20 })
          }
          .width('100%')
          .height('100%')
          .backgroundColor(this.pageBackground())
        }.tabBar('音乐')

        TabContent() {
          Column() {
            this.pageTitle('Furry 社区', '动态、评论、好友与个人主页将在后续阶段接入。')
          }
          .width('100%')
          .height('100%')
          .backgroundColor(this.pageBackground())
        }.tabBar('社区')

        TabContent() {
          Column() {
            this.pageTitle('绒宝', '绒宝基础对话与账号上下文将在后续 Beat 测试版本接入。')
          }
          .width('100%')
          .height('100%')
          .backgroundColor(this.pageBackground())
        }.tabBar('绒宝')

        TabContent() {
          Column() {
            this.pageTitle('活动中心', '活动数据接入后展示真实活动，不使用虚构数据。')
          }
          .width('100%')
          .height('100%')
          .backgroundColor(this.pageBackground())
        }.tabBar('活动中心')

        TabContent() {
          Scroll() {
            Column({ space: 12 }) {
              this.pageTitle('我的', '账号、认证、等级、成就与本地数据保护待实现。')
              Column({ space: 8 }) {
                Text('绒音官方社群')
                  .fontSize(20)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(this.primaryText())
                Text('普通用户 QQ 群：476411229')
                  .fontSize(15)
                  .fontColor(this.primaryText())
                Text('普通用户腾讯频道：pd46635899')
                  .fontSize(15)
                  .fontColor(this.primaryText())
                Text('认证用户腾讯频道：pd45588483')
                  .fontSize(15)
                  .fontColor(this.primaryText())
                Text('认证用户频道仅面向已完成绒音认证的用户。可在 QQ 内搜索对应群号或频道号加入。')
                  .fontSize(12)
                  .fontColor(this.secondaryText())
              }
              .width('100%')
              .padding(18)
              .backgroundColor(this.panelBackground())
              .borderRadius(18)
              .margin({ left: 20, right: 20 })
            }
            .width('100%')
          }
          .width('100%')
          .height('100%')
          .backgroundColor(this.pageBackground())
        }.tabBar('我的')
      }
      .barMode(BarMode.Fixed)
      .vertical(false)
      .layoutWeight(1)
      .backgroundColor(this.pageBackground())
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.pageBackground())

      if (this.showSplash) {
        Column() {
          Image($r('app.media.rongyin_splash'))
            .width('100%')
            .height('100%')
            .objectFit(ImageFit.Contain)
        }
        .width('100%')
        .height('100%')
        .backgroundColor('#080B2B')
        .opacity(this.splashOpacity)
      }
    }
  }
}
