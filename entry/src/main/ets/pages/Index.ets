import { common } from '@kit.AbilityKit';
import { RongYinAudioService } from '../service/RongYinAudioService';

@Entry
@Component
struct Index {
  @State private activeTab: string = '音乐';
  @State private currentTrack: string = '尚未选择歌曲';
  @State private playbackMessage: string = '选择本地音频开始测试';
  @State private isPlaying: boolean = false;
  private audioService: RongYinAudioService | undefined;

  aboutToAppear(): void {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    this.audioService = new RongYinAudioService(context);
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

  private async stopPlayback(): Promise<void> {
    await this.audioService?.stop();
  }

  @Builder
  private pageTitle(title: string, subtitle: string) {
    Column({ space: 8 }) {
      Text(title)
        .fontSize(28)
        .fontWeight(FontWeight.Bold)
        .fontColor('#F4F0FF')
      Text(subtitle)
        .fontSize(14)
        .fontColor('#B8B5C7')
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
    .padding(20)
  }

  build() {
    Column() {
      Row() {
        Text('🐾 绒音')
          .fontSize(24)
          .fontWeight(FontWeight.Bold)
          .fontColor('#F4F0FF')
        Blank()
        Text('HarmonyOS 原生测试版')
          .fontSize(11)
          .fontColor('#B9A2FF')
      }
      .width('100%')
      .padding({ left: 20, right: 20, top: 18, bottom: 12 })

      Tabs({ barPosition: BarPosition.End }) {
        TabContent() {
          Column({ space: 14 }) {
            this.pageTitle('让音乐被听见', '本地音乐播放与系统媒体会话测试')

            Column({ space: 10 }) {
              Text(this.currentTrack)
                .fontSize(18)
                .fontWeight(FontWeight.Medium)
                .fontColor('#F4F0FF')
                .maxLines(2)
              Text(this.playbackMessage)
                .fontSize(12)
                .fontColor('#B8B5C7')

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
            .backgroundColor('#242638')
            .borderRadius(18)
            .margin({ left: 20, right: 20 })

            Text('提示：选择的音频仅在本机播放，不会自动上传或公开。')
              .fontSize(12)
              .fontColor('#8F91A5')
              .width('100%')
              .padding({ left: 20, right: 20 })
          }
          .width('100%')
          .height('100%')
          .backgroundColor('#171923')
        }.tabBar('音乐')

        TabContent() {
          Column() {
            this.pageTitle('Furry 社区', '动态、评论、好友与个人主页将在后续阶段接入。')
          }
          .width('100%')
          .height('100%')
          .backgroundColor('#171923')
        }.tabBar('社区')

        TabContent() {
          Column() {
            this.pageTitle('活动日历', '活动数据接入后展示真实活动，不使用虚构数据。')
          }
          .width('100%')
          .height('100%')
          .backgroundColor('#171923')
        }.tabBar('活动')

        TabContent() {
          Column() {
            this.pageTitle('创作工作站', '后续接入可移植 C++ 音频核心与创作工具。')
          }
          .width('100%')
          .height('100%')
          .backgroundColor('#171923')
        }.tabBar('创作')

        TabContent() {
          Column() {
            this.pageTitle('我的', '账号、认证、等级、成就与本地数据保护待实现。')
          }
          .width('100%')
          .height('100%')
          .backgroundColor('#171923')
        }.tabBar('我的')
      }
      .barMode(BarMode.Fixed)
      .vertical(false)
      .layoutWeight(1)
      .backgroundColor('#171923')
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#171923')
  }
}
