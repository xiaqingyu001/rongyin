@Entry
@Component
struct Index {
  @State private activeTab: string = '音乐';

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
          Column() {
            this.pageTitle('让音乐被听见', '原生鸿蒙工程骨架已启动。播放器、歌单与本地音乐能力待接入。')
            Button('选择本地音乐（待接入）')
              .enabled(false)
              .margin({ top: 8 })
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
