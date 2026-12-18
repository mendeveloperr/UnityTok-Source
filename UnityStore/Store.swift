import SwiftUI
import CryptoKit
import Security
typealias DataMap = [String:Any]
let host="https://unitystore-118.nity-ok.workers.dev"
let repo="https://github.com/mendeveloperr/UnityTok-Source"
struct StoreError: LocalizedError {
 let reason:String
 var errorDescription:String? {reason}
 init(_ s:String){reason=s}
}
enum Session {
 static let query=[kSecClass:kSecClassGenericPassword,kSecAttrService:"UnityStore",kSecAttrAccount:"session"] as [CFString:Any]
 static func read()->String{
  var q=query;q[kSecReturnData]=true
  var result:CFTypeRef?
  guard SecItemCopyMatching(q as CFDictionary,&result)==errSecSuccess,let d=result as? Data else{return ""}
  return String(decoding:d,as:UTF8.self)
 }
 static func save(_ value:String){
  SecItemDelete(query as CFDictionary)
  if value.isEmpty{return}
  var q=query;q[kSecValueData]=Data(value.utf8);q[kSecAttrAccessible]=kSecAttrAccessibleWhenUnlockedThisDeviceOnly
  SecItemAdd(q as CFDictionary,nil)
 }
}
@MainActor final class Model:ObservableObject{
 @Published var version=""
 @Published var url=""
 @Published var digest=""
 @Published var uid=""
 @Published var error=""
 @Published var status=""
 @Published var code=""
 @Published var build=""
 @Published var name=""
 @Published var link=""
 @Published var signingIn=false
 @Published var admin=false
 @Published var busy=false
 @Published var file:URL?
 func call(_ route:String,_ body:DataMap=[:])async throws->DataMap{
  var r=URLRequest(url:URL(string:host+"/"+route)!)
  r.timeoutInterval=15
  r.cachePolicy = .reloadIgnoringLocalCacheData
  if route != "latest"{
   r.httpMethod="POST";r.setValue("application/json",forHTTPHeaderField:"Content-Type")
   r.setValue(Session.read(),forHTTPHeaderField:"Authorization")
   r.httpBody=try JSONSerialization.data(withJSONObject:body)
  }
  let (d,response)=try await URLSession.shared.data(for:r)
  let c=(response as? HTTPURLResponse)?.statusCode
  guard c==200,let obj=try JSONSerialization.jsonObject(with:d) as? DataMap else{
   if c==401 || c==403{logout()}
   throw StoreError(c==403 ? "Доступ ограничен." : c==401 ? "Введи новый код из бота." : "Ошибка запроса. Проверь данные и подключение.")
  }
  return obj
 }
 func run(_ work:@escaping ()async throws->Void){
  if busy{return};busy=true;error=""
  Task{defer{busy=false};do{try await work()}catch{self.error=error.localizedDescription}}
 }
 func refresh()async throws{
  let data=try await call("latest")
  version=data["version"] as? String ?? "";url=data["url"] as? String ?? "";digest=data["sha"] as? String ?? ""
  file=saved
  if !signingIn && !Session.read().isEmpty{try await account(false)}
 }
 func signIn(){
  guard !signingIn else{return}
  let raw=code.lowercased()
  guard let range=raw.range(of:"(?<![a-z0-9])[a-f0-9]{12}(?![a-z0-9])",options:.regularExpression) else{
   error="Скопируй 12 символов из сообщения @unitytokbot. Код действует пять минут."
   return
  }
  code=String(raw[range]);signingIn=true;error=""
  Task{
   defer{signingIn=false}
   do{try await account(true)}
   catch{self.error=error.localizedDescription}
  }
 }
 func account(_ login:Bool)async throws{
  let d=try await call(login ? "login":"me",["code":code.trimmingCharacters(in:.whitespacesAndNewlines)])
  if let t=d["token"] as? String{Session.save(t)}
  code="";uid=d["uid"] as? String ?? "";admin=d["admin"] as? Bool == true
 }
 func logout(){Session.save("");uid="";admin=false}
 static var folder:URL {FileManager.default.urls(for:.cachesDirectory,in:.userDomainMask)[0].appendingPathComponent("UnityStoreIPA")}
 var saved:URL?{
  guard !version.isEmpty else{return nil}
  let path=Self.folder.appendingPathComponent("UnityTok-"+version+"-release.ipa")
  return FileManager.default.fileExists(atPath:path.path) ? path:nil
 }
 func clear()throws{
  if FileManager.default.fileExists(atPath:Self.folder.path){try FileManager.default.removeItem(at:Self.folder)}
  file=nil
 }
 func download()async throws{
  guard let u=URL(string:url),u.scheme=="https" else{throw StoreError("Нет стабильной сборки")}
  status="1/3 · Скачивание IPA"
  defer{status=""}
  let (tmp,res)=try await URLSession.shared.download(from:u)
  guard (res as? HTTPURLResponse)?.statusCode==200 else{throw StoreError("Не удалось скачать IPA")}
  status="2/3 · Проверка файла"
  let expected=digest
  try await Task.detached {
   let f=try FileHandle(forReadingFrom:tmp);defer{try? f.close()}
   guard try f.read(upToCount:4)==Data([80,75,3,4]) else{throw StoreError("Загружен неверный формат")}
   try f.seek(toOffset:0)
   var h=SHA256()
   while let part=try f.read(upToCount:1048576), !part.isEmpty{h.update(data:part)}
   let hex=h.finalize().map{String(format:"%02x",$0)}.joined()
   if !expected.isEmpty && expected != "sha256:"+hex{throw StoreError("Контрольная сумма не совпала")}
  }.value
  let dir=Self.folder
  try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
  let path=dir.appendingPathComponent("UnityTok-"+version+"-release.ipa")
  if FileManager.default.fileExists(atPath:path.path){_ = try FileManager.default.replaceItemAt(path,withItemAt:tmp)}
  else{try FileManager.default.moveItem(at:tmp,to:path)}
  file=path
 }
}
struct Share:UIViewControllerRepresentable{
 let file:URL
 func makeUIViewController(context:Context)->UIActivityViewController{UIActivityViewController(activityItems:[file],applicationActivities:nil)}
 func updateUIViewController(_ controller:UIActivityViewController,context:Context){}
}

private let blue=Color(red:0.68,green:0.87,blue:1)
private let ink=Color(red:0.055,green:0.13,blue:0.22)
private let panel=Color(red:0.073,green:0.107,blue:0.164)
private let muted=Color(red:0.66,green:0.73,blue:0.82)
private let tg=URL(string:"https://t.me/unitytok")!
extension View{
 func card(_ color:Color=panel)->some View{
  self.padding(18).frame(maxWidth:.infinity,alignment:.leading).background(color,in:RoundedRectangle(cornerRadius:29,style:.continuous))
   .overlay(RoundedRectangle(cornerRadius:29,style:.continuous).stroke(.white.opacity(0.055)))
 }
 func roundType(_ size:CGFloat,_ weight:Font.Weight = .bold)->some View{
  font(.system(size:size,weight:weight,design:.rounded))
 }
}
struct Home:View{
 @StateObject var m=Model()
 @State var settings=false
 @State var detail=false
 @State var search=false
 @State var account=false
 @State var show=false
 @State var expanded=true
 @State var help=false
 @State var query=""
 @AppStorage("store.auto") var auto=true
 @Environment(\.scenePhase) var phase
 var version:String{m.version.isEmpty ? "Проверка…":m.version}
 var body:some View{
  ZStack{
   RadialGradient(colors:[Color(red:0.133,green:0.2,blue:0.31),Color(red:0.031,green:0.053,blue:0.09)],center:.top,startRadius:0,endRadius:410).ignoresSafeArea()
   VStack(spacing:0){
    header.padding(.horizontal,16).padding(.vertical,12)
    ScrollView{
     VStack(alignment:.leading,spacing:15){
      if detail{product}else if settings{preferences}else{catalog}
     }.padding(.horizontal,16).padding(.top,6).padding(.bottom,24)
    }.scrollDismissesKeyboard(.interactively).id(detail ? 2 : settings ? 1:0)
    if !detail{
     HStack(spacing:5){
      tab(false,"Магазин","bag.fill")
      tab(true,"Настройки","gearshape.fill")
     }.padding(6).background(Color(red:0.10,green:0.15,blue:0.235),in:Capsule()).padding(.vertical,10)
    }
   }
  }.preferredColorScheme(.dark).tint(blue).foregroundStyle(Color.white)
   .alert("UnityStore",isPresented:Binding(get:{!m.error.isEmpty},set:{if !$0{m.error=""}})){Button("ОК"){m.error=""}}message:{Text(m.error)}
   .sheet(isPresented:$show){if let url=m.file{Share(file:url)}}
   .onAppear{m.run{try await m.refresh()}}
   .onChange(of:phase){p in if p == .active && auto && !m.signingIn{m.run{try await m.refresh()}}}
   .onOpenURL{url in if url.host=="update"{detail=true;settings=false;m.run{try await m.refresh()}}}
 }
 func tab(_ selected:Bool,_ title:String,_ symbol:String)->some View{
  Button{withAnimation(.easeInOut(duration:0.22)){settings=selected;search=false;query=""}}label:{
   HStack(spacing:9){Image(systemName:symbol);if settings==selected{Text(title)}}
    .roundType(17,.heavy).padding(.horizontal,20).frame(height:50)
    .foregroundColor(settings==selected ? ink:.white).background(settings==selected ? blue:.clear,in:Capsule())
  }.accessibilityLabel(title)
 }
 var header:some View{
  HStack(spacing:10){
   if detail{
    Button{detail=false}label:{Image(systemName:"arrow.left").frame(width:40,height:44)}.accessibilityLabel("Назад")
    Text("UnityTok")
   }else if settings{Text("Настройки")}
   else{
    Image("logo").resizable().frame(width:36,height:36).clipShape(RoundedRectangle(cornerRadius:11))
    Text("UnityStore").lineLimit(1).minimumScaleFactor(0.66)
   }
   Spacer()
   if m.busy{ProgressView()}
   if !detail && !settings{
    Button{search.toggle();query=""}label:{Image(systemName:search ? "xmark":"magnifyingglass").frame(width:40,height:44)}.accessibilityLabel("Поиск")
    Button{settings=true;account=true}label:{
     if m.admin{avatar}else{Image(systemName:m.uid.isEmpty ? "person.crop.circle":"person.crop.circle.fill").frame(width:44,height:44)}
    }.accessibilityLabel("Аккаунт")
   }
  }.roundType(26,.heavy)
 }
 var avatar:some View{Image("mentaldev").resizable().scaledToFill().frame(width:32,height:32).clipShape(Circle())}
 func icon(_ n:CGFloat)->some View{Image("unitytok").resizable().frame(width:n,height:n).clipShape(RoundedRectangle(cornerRadius:n*0.29,style:.continuous))}
 var author:some View{HStack(spacing:7){avatar;Text("mentaldev").roundType(16,.bold).foregroundStyle(LinearGradient(colors:[blue,.indigo],startPoint:.leading,endPoint:.trailing))}}
 @ViewBuilder var catalog:some View{
  if search{TextField("Название или автор",text:$query).textFieldStyle(.roundedBorder)}
  if query.isEmpty || "UnityTok mentaldev TikTok".localizedCaseInsensitiveContains(query){
   Button{detail=true}label:{
    HStack(spacing:15){
     icon(82)
     VStack(alignment:.leading,spacing:8){
      HStack{Text("UnityTok").roundType(23,.heavy);Image(systemName:"checkmark.seal.fill").foregroundColor(blue)}
      author
      Text("Темы, загрузки и управление видео в TikTok для iPhone.").roundType(15,.medium).foregroundColor(muted).fixedSize(horizontal:false,vertical:true)
      HStack{Text(version).padding(.horizontal,12).padding(.vertical,5).background(.white.opacity(0.07),in:Capsule());Spacer();Image(systemName:"chevron.right")}.foregroundColor(blue).roundType(14)
     }
    }.card()
   }.buttonStyle(.plain)
  }else{Text("Ничего не найдено").card()}
  Link(destination:tg){
   HStack(spacing:16){
    Image(systemName:"paperplane.fill").roundType(21).foregroundColor(ink).frame(width:52,height:52).background(blue,in:Circle())
    VStack(alignment:.leading,spacing:4){Text("Telegram-канал").roundType(18);Text("Новости и обновления\n@unitytok").roundType(15,.medium).foregroundColor(muted)}
    Spacer();Image(systemName:"arrow.up.right").foregroundColor(blue)
   }.card(Color(red:0.14,green:0.21,blue:0.33))
  }.buttonStyle(.plain)
 }
 @ViewBuilder var product:some View{
  HStack(spacing:18){
   icon(96)
   VStack(alignment:.leading,spacing:9){Text("UnityTok").roundType(29,.heavy);author;Text("Версия "+version).roundType(15).foregroundColor(muted)}
  }.padding(.top,12)
  Button{
   if m.file != nil{show=true}else{m.run{try await m.download();show=true}}
  }label:{
   Label(!m.status.isEmpty ? m.status : m.file==nil ? "Скачать IPA":"Передать на подпись",systemImage:m.file==nil ? "arrow.down.circle.fill":"square.and.arrow.up")
    .roundType(18,.heavy).frame(maxWidth:.infinity,minHeight:54).foregroundColor(ink).background(blue,in:Capsule())
  }.disabled(m.url.isEmpty || m.busy)
  VStack(alignment:.leading,spacing:10){
   Text("Описание").roundType(19)
   Text("Настрой ленту TikTok под себя. Выбирай оформление, меняй скорость видео и сохраняй ролики и фотографии. Мод уже встроен в IPA. Для установки передай файл в ESign или Feather.").roundType(16,.medium).foregroundColor(muted)
  }.card()
  HStack(spacing:10){
   Link(destination:tg){Label("Telegram",systemImage:"paperplane.fill").padding(.horizontal,16).frame(height:44).overlay(Capsule().stroke(blue.opacity(0.55)))}
   Link(destination:URL(string:repo)!){Label("Исходники",systemImage:"chevron.left.forwardslash.chevron.right").padding(.horizontal,16).frame(height:44).overlay(Capsule().stroke(blue.opacity(0.55)))}
  }.roundType(15).foregroundColor(blue).minimumScaleFactor(0.8)
  DisclosureGroup(isExpanded:$expanded){
   VStack(alignment:.leading,spacing:9){
    Text("UnityTok "+version)
    if version=="1.1.7"{
     Text("• Сетка и список в настройках\n• Отдельный акцент для каждой темы\n• Ускорение видео до 5×\n• Поиск следующей части ролика")
    }
    Link("История версий",destination:URL(string:repo+"/blob/main/CHANGELOG.md")!)
   }.roundType(15,.medium).foregroundColor(muted).frame(maxWidth:.infinity,alignment:.leading).padding(.top,6)
  }label:{Text("Что нового").roundType(19)}.card()
 }
 func title(_ text:String)->some View{Text(text).roundType(16).foregroundColor(blue).padding(.leading,8).padding(.top,7)}
 func row(_ symbol:String,_ text:String,_ caption:String="")->some View{
  HStack(spacing:13){
   Image(systemName:symbol).frame(width:43,height:43).background(.white.opacity(0.05),in:Circle())
   VStack(alignment:.leading,spacing:3){Text(text).roundType(17);if !caption.isEmpty{Text(caption).roundType(14,.medium).foregroundColor(muted)}}
  }
 }
 @ViewBuilder var preferences:some View{
  title("Аккаунт")
  DisclosureGroup(isExpanded:$account){
   VStack(alignment:.leading,spacing:14){
  if m.uid.isEmpty{
   Link("Получить код у @unitytokbot",destination:URL(string:"https://t.me/unitytokbot?start=login")!)
   TextField("Код из Telegram",text:$m.code)
    .textContentType(.oneTimeCode).keyboardType(.asciiCapable)
    .textInputAutocapitalization(.never).autocorrectionDisabled().privacySensitive()
    .font(.system(.body,design:.monospaced)).submitLabel(.done).onSubmit{m.signIn()}
   Button{
    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder),to:nil,from:nil,for:nil)
    m.signIn()
   }label:{
    HStack{if m.signingIn{ProgressView().tint(.white)}
     Text(m.signingIn ? "Проверка кода…" : "Привязать аккаунт").fontWeight(.semibold)
    }.frame(maxWidth:.infinity,minHeight:32)
   }.buttonStyle(.borderedProminent).tint(.blue).disabled(m.signingIn)
   Text("Введи код из 12 символов в течение пяти минут.").font(.footnote).foregroundStyle(.secondary)
  }else{
   Text("Аккаунт · "+m.uid)

    Button("Выйти",role:.destructive){m.logout()}
   }
   }.padding(.top,16)
  }label:{
   if m.admin{author}else{row("person.fill",m.uid.isEmpty ? "Войти через Telegram":"Telegram",m.uid.isEmpty ? "Привязать аккаунт":"ID "+m.uid)}
  }.card()
  if m.admin{
   title("Управление")
   VStack(spacing:12){
    TextField("Номер сборки",text:$m.build).keyboardType(.numberPad)
    TextField("Версия",text:$m.name)
    TextField("HTTPS-ссылка на IPA",text:$m.link).textInputAutocapitalization(.never)
    Button("Опубликовать"){m.run{_ = try await m.call("publish",["build":m.build,"version":m.name,"url":m.link]);try await m.refresh();m.error="Обновление опубликовано"}}
   }.textFieldStyle(.roundedBorder).card()
  }
  title("Обновления")
  VStack(alignment:.leading,spacing:16){
   Toggle(isOn:$auto){row("bell.fill","Автопроверка","При возврате в магазин")}.tint(.blue)
   Divider()
   Button{m.run{try await m.refresh();m.error="Доступна версия "+version}}label:{row("arrow.clockwise","Проверить сейчас")}.disabled(m.busy)
  }.card()
  title("Хранилище")
  Button{do{try m.clear()}catch{m.error=error.localizedDescription}}label:{
   row("trash","Очистить загрузки",m.file==nil ? "Нет текущей загрузки":"UnityTok "+version).card()
  }.disabled(m.busy)
  title("Помощь")
  DisclosureGroup(isExpanded:$help){Text("Открой UnityTok в магазине и скачай IPA. В меню «Поделиться» выбери приложение для подписи. Если его нет в списке, сохрани IPA в «Файлы» и импортируй вручную.").foregroundColor(muted).padding(.top,8)}label:{row("signature","Как подписать IPA")}.card()
  title("О приложении")
  Link(destination:URL(string:repo)!){row("info.circle","UnityStore 1.0.2","mentaldev · Исходный код").card()}
 }
}
@main struct UnityStore:App{var body:some Scene{WindowGroup{Home()}}}
