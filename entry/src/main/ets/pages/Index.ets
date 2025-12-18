// Index.ets
import fs from '@ohos.file.fs';
import common from '@ohos.app.ability.common';
import promptAction from '@ohos.promptAction';
import util from '@ohos.util';

interface FileInfo {
  name: string;
  path: string;
  isFolder: boolean;
  size: number;
  modifyTime: string;
}

// 为文件读写操作定义类型
interface ReadOptions {
  offset?: number;
  length?: number;
  position?: number;
}

interface WriteOptions {
  offset?: number;
  length?: number;
  position?: number;
  encoding?: string;
}

@Entry
@Component
struct Index {
  @State fileList: FileInfo[] = [];
  @State filterType: string = "all";
  @State currentDir: string = "";
  @State selectedFile: FileInfo | null = null;

  @State sortType: string = "name";
  @State sortAscending: boolean = true;

  @State showCreateFile: boolean = false;
  @State showFileContent: boolean = false;
  @State fileContent: string = "";

  @State @Watch('onShowFileInfoChange')
  showFileInfo: boolean = false;

  aboutToAppear() {
    const context = getContext(this) as common.UIAbilityContext;
    this.currentDir = context.filesDir;
    this.loadFileList();
  }

  onShowFileInfoChange(newValue: boolean) {
    if (newValue && this.selectedFile) {
      setTimeout(() => {
        AlertDialog.show({
          title: "文件信息",
          message: `名称：${this.selectedFile!.name}\n路径：${this.selectedFile!.path}\n类型：${this.selectedFile!.isFolder ? "文件夹" : "文件"}\n大小：${this.selectedFile!.isFolder ? "—" : `${(this.selectedFile!.size / 1024).toFixed(2)} KB`}\n修改时间：${this.selectedFile!.modifyTime}`,
          primaryButton: {
            value: "关闭",
            action: () => {
              this.showFileInfo = false;
            }
          }
        });
      }, 0);
    }
  }

  loadFileList() {
    try {
      const tempList: FileInfo[] = [];
      const files = fs.listFileSync(this.currentDir);

      files.forEach((file: string) => {
        const filePath = this.currentDir + "/" + file;
        try {
          const stat = fs.statSync(filePath);
          const modifyTime = new Date(stat.mtime).toLocaleString();
          tempList.push({
            name: file,
            path: filePath,
            isFolder: stat.isDirectory(),
            size: stat.isDirectory() ? 0 : stat.size,
            modifyTime: modifyTime
          });
        } catch (e) {
          console.warn(`跳过无法访问的文件: ${filePath}`);
        }
      });

      // 先筛选
      let filteredList = tempList.filter((item: FileInfo) => {
        if (this.filterType === "all") return true;
        if (this.filterType === "file") return !item.isFolder;
        if (this.filterType === "folder") return item.isFolder;
        return true;
      });

      // 再排序
      this.fileList = this.sortFileList(filteredList);
    } catch (error) {
      console.error("加载文件列表异常:", error);
      promptAction.showToast({
        message: '加载文件列表失败',
        duration: 2000
      });
    }
  }

  // 查看文件内容
  viewFileContent(file: FileInfo) {
    if (file.isFolder) {
      return;
    }

    // 只支持.txt文件
    if (!file.name.toLowerCase().endsWith('.txt')) {
      promptAction.showToast({
        message: '只支持查看.txt文件',
        duration: 2000
      });
      return;
    }

    try {
      promptAction.showToast({
        message: '正在读取文件...',
        duration: 1000
      });

      // 使用正确的方式读取文件
      const fileHandle = fs.openSync(file.path, fs.OpenMode.READ_ONLY);
      const stat = fs.statSync(file.path);
      const fileSize = stat.size;

      // 限制读取大小（最大50KB）
      const maxSize = 50 * 1024;
      const readSize = Math.min(fileSize, maxSize);

      // 创建缓冲区
      const buffer = new ArrayBuffer(readSize);
      const options: ReadOptions = {
        offset: 0,
        length: readSize
      };

      // 读取文件
      fs.readSync(fileHandle.fd, buffer, options);
      fs.closeSync(fileHandle);

      // 解码内容
      const decoder = new util.TextDecoder('utf-8');
      let content = decoder.decodeWithStream(new Uint8Array(buffer), { stream: false });

      // 如果文件过大，显示截断提示
      if (fileSize > maxSize) {
        content += `\n\n...（文件过大，已截断前${readSize}字节）`;
      }

      this.fileContent = content;
      this.selectedFile = file;
      this.showFileContent = true;

    } catch (error) {
      console.error('读取文件失败:', error);
      promptAction.showToast({
        message: '读取文件失败',
        duration: 2000
      });
    }
  }

  // 关闭文件内容
  closeFileContent() {
    this.showFileContent = false;
    this.fileContent = "";
    this.selectedFile = null;
  }

  // 文件排序函数
  sortFileList(list: FileInfo[]): FileInfo[] {
    const sortedList = [...list];

    sortedList.sort((a: FileInfo, b: FileInfo) => {
      if (a.isFolder && !b.isFolder) return -1;
      if (!a.isFolder && b.isFolder) return 1;
      return 0;
    });

    sortedList.sort((a: FileInfo, b: FileInfo) => {
      let compareResult = 0;

      switch (this.sortType) {
        case "name":
          compareResult = a.name.localeCompare(b.name);
          break;
        case "size":
          compareResult = a.size - b.size;
          break;
        case "time":
          const timeA = new Date(a.modifyTime).getTime();
          const timeB = new Date(b.modifyTime).getTime();
          compareResult = timeA - timeB;
          break;
        default:
          compareResult = 0;
      }

      return this.sortAscending ? compareResult : -compareResult;
    });

    return sortedList;
  }

  // 切换排序方式
  toggleSort(type: string) {
    if (this.sortType === type) {
      this.sortAscending = !this.sortAscending;
    } else {
      this.sortType = type;
      this.sortAscending = true;
    }
    this.fileList = this.sortFileList(this.fileList);
  }

  // 刷新文件列表
  refreshFileList() {
    this.loadFileList();
    promptAction.showToast({
      message: '文件列表已刷新',
      duration: 1500
    });
  }

  // 创建示例文件
  createExampleFile() {
    const fileName = `示例文件_${new Date().getTime()}.txt`;
    const filePath = this.currentDir + "/" + fileName;
    const content = `这是一个示例文本文件

创建时间：${new Date().toLocaleString()}
文件大小：约1KB
文件格式：TXT

文件内容示例：
  这是第一行文本
  这是第二行文本
  这是第三行文本

编码测试：
  Hello World!
  你好，世界！

点击此文件可以查看内容。`;

    try {
      // 使用正确的方式创建和写入文件
      const fileHandle = fs.openSync(filePath, fs.OpenMode.CREATE | fs.OpenMode.READ_WRITE);

      // 编码内容
      const encoder = new util.TextEncoder();
      const encodedContent = encoder.encodeInto(content);

      // 写入文件
      const writeOptions: WriteOptions = {
        offset: 0,
        length: encodedContent.byteLength
      };

      fs.writeSync(fileHandle.fd, encodedContent, writeOptions);
      fs.closeSync(fileHandle);

      promptAction.showToast({
        message: '示例文件创建成功',
        duration: 2000
      });

      // 刷新文件列表
      this.loadFileList();

    } catch (error) {
      console.error('创建文件失败:', error);
      promptAction.showToast({
        message: '创建文件失败',
        duration: 2000
      });
    }
  }

  // 创建示例文件夹
  createExampleFolder() {
    const folderName = `示例文件夹_${new Date().getTime()}`;
    const folderPath = this.currentDir + "/" + folderName;

    try {
      fs.mkdirSync(folderPath);

      promptAction.showToast({
        message: '示例文件夹创建成功',
        duration: 2000
      });

      // 刷新文件列表
      this.loadFileList();

    } catch (error) {
      console.error('创建文件夹失败:', error);
      promptAction.showToast({
        message: '创建文件夹失败',
        duration: 2000
      });
    }
  }

  // 处理文件点击
  handleFileClick(file: FileInfo) {
    if (file.name.includes('示例文件')) {
      this.viewFileContent(file);
    } else {
      this.selectedFile = file;
      this.showFileInfo = true;
    }
  }

  build() {
    Column({ space: 15 }) {
      // 标题栏
      Row({ space: 10 }) {
        Text("我的文件管理器")
          .fontSize(22)
          .fontWeight(FontWeight.Bold)
          .margin({ top: 20 })
          .flexGrow(1);

        Button("🔄")
          .onClick(() => this.refreshFileList())
          .fontSize(18)
          .padding(8)
          .backgroundColor("#f0f0f0")
          .borderRadius(20);

        Button("＋")
          .onClick(() => {
            this.showCreateFile = !this.showCreateFile;
          })
          .fontSize(18)
          .padding(8)
          .backgroundColor(this.showCreateFile ? "#007AFF" : "#f0f0f0")
          .fontColor(this.showCreateFile ? Color.White : Color.Black)
          .borderRadius(20);
      }
      .padding({ left: 15, right: 15 });

      // 文件内容查看面板
      if (this.showFileContent && this.selectedFile) {
        Column({ space: 10 }) {
          Row({ space: 10 }) {
            Text(this.selectedFile.name)
              .fontSize(18)
              .fontWeight(FontWeight.Bold)
              .fontColor("#007AFF")
              .flexGrow(1);

            Button("✕")
              .onClick(() => this.closeFileContent())
              .fontSize(16)
              .padding(8)
              .backgroundColor("#f0f0f0")
              .borderRadius(20);
          }
          .width("100%");

          // 文件内容显示区域
          Scroll() {
            Column({ space: 8 }) {
              Text(this.fileContent)
                .fontSize(14)
                .fontColor("#333")
                .textAlign(TextAlign.Start)
                .width("100%");
            }
            .padding(15)
          }
          .backgroundColor(Color.White)
          .border({ width: 1, color: "#e0e0e0" })
          .borderRadius(8)
          .height(300);

          Button("关闭")
            .onClick(() => this.closeFileContent())
            .width("100%")
            .backgroundColor("#007AFF")
            .fontColor(Color.White);
        }
        .padding(15)
        .backgroundColor("#f8f8f8")
        .borderRadius(10)
        .border({ width: 1, color: "#e0e0e0" })
        .margin({ left: 15, right: 15 })
        .margin({ bottom: 10 });
      }

      // 创建文件选项面板
      if (this.showCreateFile) {
        Column({ space: 10 }) {
          Text("创建示例")
            .fontSize(16)
            .fontWeight(FontWeight.Medium)
            .fontColor("#007AFF")
            .width("100%")
            .textAlign(TextAlign.Center);

          Row({ space: 10 }) {
            Button("新建文件")
              .onClick(() => {
                this.createExampleFile();
                this.showCreateFile = false;
              })
              .fontSize(14)
              .padding({ left: 12, right: 12, top: 8, bottom: 8 })
              .backgroundColor("#34C759")
              .fontColor(Color.White)
              .flexGrow(1);

            Button("新建文件夹")
              .onClick(() => {
                this.createExampleFolder();
                this.showCreateFile = false;
              })
              .fontSize(14)
              .padding({ left: 12, right: 12, top: 8, bottom: 8 })
              .backgroundColor("#007AFF")
              .fontColor(Color.White)
              .flexGrow(1);
          }
          .width("100%");

          Text("创建示例文件用于测试排序功能")
            .fontSize(12)
            .fontColor("#666")
            .width("100%")
            .textAlign(TextAlign.Center);
        }
        .padding(12)
        .backgroundColor("#f8f8f8")
        .borderRadius(10)
        .border({ width: 1, color: "#e0e0e0" })
        .margin({ left: 15, right: 15 })
        .margin({ bottom: 10 });
      }

      // 排序工具栏
      Row({ space: 8 }) {
        Text("排序:")
          .fontSize(14)
          .fontColor("#666");

        Button("名称")
          .onClick(() => this.toggleSort("name"))
          .fontSize(14)
          .padding({ left: 12, right: 12, top: 6, bottom: 6 })
          .backgroundColor(this.sortType === "name" ? "#007AFF" : "#f5f5f5")
          .fontColor(this.sortType === "name" ? Color.White : Color.Black);

        Button("大小")
          .onClick(() => this.toggleSort("size"))
          .fontSize(14)
          .padding({ left: 12, right: 12, top: 6, bottom: 6 })
          .backgroundColor(this.sortType === "size" ? "#007AFF" : "#f5f5f5")
          .fontColor(this.sortType === "size" ? Color.White : Color.Black);

        Button("时间")
          .onClick(() => this.toggleSort("time"))
          .fontSize(14)
          .padding({ left: 12, right: 12, top: 6, bottom: 6 })
          .backgroundColor(this.sortType === "time" ? "#007AFF" : "#f5f5f5")
          .fontColor(this.sortType === "time" ? Color.White : Color.Black);

        Text(this.sortAscending ? "↑" : "↓")
          .fontSize(16)
          .fontColor("#007AFF")
          .margin({ left: 5 });
      }
      .padding({ left: 15, right: 15 })
      .margin({ bottom: 10 });

      // 筛选工具栏
      Row({ space: 10 }) {
        Button("全部")
          .onClick(() => {
            this.filterType = "all";
            this.loadFileList();
          })
          .backgroundColor(this.filterType === "all" ? "#007AFF" : "#f5f5f5")
          .fontColor(this.filterType === "all" ? Color.White : Color.Black);

        Button("文件")
          .onClick(() => {
            this.filterType = "file";
            this.loadFileList();
          })
          .backgroundColor(this.filterType === "file" ? "#007AFF" : "#f5f5f5")
          .fontColor(this.filterType === "file" ? Color.White : Color.Black);

        Button("文件夹")
          .onClick(() => {
            this.filterType = "folder";
            this.loadFileList();
          })
          .backgroundColor(this.filterType === "folder" ? "#007AFF" : "#f5f5f5")
          .fontColor(this.filterType === "folder" ? Color.White : Color.Black);
      }
      .padding({ left: 15, right: 15 })
      .margin({ bottom: 10 });

      // 当前路径和文件统计
      Column({ space: 4 }) {
        Text(`当前目录: ${this.currentDir}`)
          .fontSize(12)
          .fontColor("#666")
          .padding({ left: 15, right: 15 })
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis });

        Text(`共 ${this.fileList.length} 个文件/文件夹`)
          .fontSize(12)
          .fontColor("#666")
          .padding({ left: 15, right: 15 });
      }
      .width("100%");

      List({ space: 8 }) {
        if (this.fileList.length === 0) {
          ListItem() {
            Column({ space: 12 }) {
              Text("📁")
                .fontSize(40)
                .fontColor("#ccc");
              Text("当前目录为空")
                .fontSize(16)
                .fontColor("#999");
              Text("点击右上角'+'按钮创建示例文件")
                .fontSize(12)
                .fontColor("#aaa");
              Button("创建示例文件")
                .onClick(() => {
                  this.createExampleFile();
                  this.showCreateFile = false;
                })
                .fontSize(14)
                .padding({ left: 20, right: 20, top: 8, bottom: 8 })
                .backgroundColor("#34C759")
                .fontColor(Color.White)
                .margin({ top: 10 });
            }
            .width("100%")
            .height(200)
            .justifyContent(FlexAlign.Center)
            .alignItems(HorizontalAlign.Center);
          }
        } else {
          ForEach(this.fileList, (file: FileInfo) => {
            ListItem() {
              Row({ space: 12 }) {
                // 图标
                Column({ space: 2 }) {
                  Text(file.isFolder ? "📁" : "📄")
                    .fontSize(20);
                }
                .width(30)
                .alignItems(HorizontalAlign.Center);

                // 文件信息
                Column({ space: 4 }) {
                  Text(file.name)
                    .fontSize(16)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis });

                  Row({ space: 4 }) {
                    Text(file.isFolder ? "文件夹" : "文件")
                      .fontSize(12)
                      .fontColor("#666");

                    if (file.name.includes('示例文件')) {
                      Text("[可查看]")
                        .fontSize(10)
                        .fontColor("#34C759")
                        .backgroundColor("#E8F5E8")
                        .padding({ left: 4, right: 4, top: 1, bottom: 1 })
                        .borderRadius(3);
                    }
                  }

                  Text(`修改时间: ${file.modifyTime}`)
                    .fontSize(12)
                    .fontColor("#999");
                }
                .flexGrow(1);

                // 大小
                Text(file.isFolder ? "—" : `${(file.size / 1024).toFixed(2)} KB`)
                  .fontSize(12)
                  .fontColor("#666")
                  .width(80)
                  .textAlign(TextAlign.End);
              }
              .padding(12)
              .backgroundColor(Color.White)
              .borderRadius(8)
              .border({ width: 1, color: "#f0f0f0" })
              .onClick(() => this.handleFileClick(file));
            }
          }, (file: FileInfo) => file.path);
        }
      }
      .width("100%")
      .height("100%")
      .padding({ left: 15, right: 15, bottom: 20 })
      .backgroundColor("#fafafa");
    }
    .width("100%")
    .height("100%")
    .backgroundColor(Color.White);
  }
}