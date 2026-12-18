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
 @Published var review=""
 @Published var build=""
 @Published var name=""
 @Published var link=""
 @Published var signingIn=false
 @Published var admin=false
 @Published var busy=false
 @Published var items:[DataMap]=[]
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
  if admin {try await reviews()}
 }
 func logout(){Session.save("");uid="";admin=false;items=[]}
 func reviews()async throws{items=try await call("reviews")["items"] as? [DataMap] ?? []}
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
  let dir=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
  let path=dir.appendingPathComponent("UnityTok-"+version+"-release.ipa")
  try FileManager.default.moveItem(at:tmp,to:path)
  file=path
 }
}
struct Share:UIViewControllerRepresentable{
 let file:URL
 func makeUIViewController(context:Context)->UIActivityViewController{UIActivityViewController(activityItems:[file],applicationActivities:nil)}
 func updateUIViewController(_ controller:UIActivityViewController,context:Context){}
}
struct Home:View{
 @StateObject var m=Model()
 @State var show=false
 @Environment(\.scenePhase) var phase
 var body:some View{
 NavigationStack{
 List{
 Section{
  HStack(spacing:16){
   Image("logo").resizable().frame(width:74,height:74).clipShape(RoundedRectangle(cornerRadius:18))
   VStack(alignment:.leading){Text("UnityTok").font(.title.bold());Text(m.version.isEmpty ? "Проверка обновлений" : "Стабильная · "+m.version).foregroundStyle(.secondary)}
  }
  Button{m.run{try await m.download();show=true}}label:{Label(m.status.isEmpty ? "Скачать IPA" : m.status,systemImage:"arrow.down.circle.fill").frame(maxWidth:.infinity)}.buttonStyle(.borderedProminent).disabled(m.url.isEmpty || m.busy)
  if m.file != nil{Button("3/3 · Передать на подпись"){show=true}}
 }footer:{Text("Мод уже встроен. После скачивания выбери ESign или Feather, подпиши и установи файл.")}
 Section("UnityTok"){
  Link("Открытый код",destination:URL(string:repo)!)
  Link("Канал в Telegram",destination:URL(string:"https://t.me/unitytok")!)
  Button("Проверить обновления"){m.run{try await m.refresh()}}
 }
 Section("Telegram"){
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
   TextField("Отзыв о моде",text:$m.review,axis:.vertical).lineLimit(2...5)
   Button("Отправить отзыв"){m.run{_ = try await m.call("review",["text":m.review]);m.review="";m.error="Спасибо за отзыв!"}}.disabled(m.review.isEmpty || m.review.count>360)
   Button("Выйти",role:.destructive){m.logout()}
  }
 }
 if m.admin{Section("Администратор"){
  TextField("Номер сборки",text:$m.build).keyboardType(.numberPad)
  TextField("Версия",text:$m.name)
  TextField("HTTPS-ссылка на IPA",text:$m.link).textInputAutocapitalization(.never)
  Button("Опубликовать"){m.run{_ = try await m.call("publish",["build":m.build,"version":m.name,"url":m.link]);try await m.refresh()}}
  Button("Обновить отзывы"){m.run{try await m.reviews()}}
  ForEach(Array(m.items.enumerated()),id:\.offset){entry in
   let x=entry.element
   VStack(alignment:.leading){Text(x["uid"] as? String ?? "").font(.caption);Text(x["text"] as? String ?? "")}
   .swipeActions{Button("Удалить",role:.destructive){m.run{_ = try await m.call("delete",["key":x["key"] as? String ?? ""]);try await m.reviews()}}}
  }
 }}
 }.navigationTitle("UnityStore").overlay(alignment:.top){if m.busy{ProgressView()}}
 .alert("UnityStore",isPresented:Binding(get:{!m.error.isEmpty},set:{if !$0{m.error=""}})){Button("ОК"){m.error=""}}message:{Text(m.error)}
 .sheet(isPresented:$show){if let url=m.file{Share(file:url)}}
 .onAppear{m.run{try await m.refresh()}}
 .onChange(of:phase){p in if p == .active && !m.uid.isEmpty{m.run{try await m.refresh()}}}
 .onOpenURL{url in if url.host=="update"{m.run{try await m.refresh()}}}
 }
 }
}
@main struct UnityStore:App{var body:some Scene{WindowGroup{Home()}}}
