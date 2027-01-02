import SwiftUI
import FirebaseAuth
import FirebaseFirestore
import Combine
import FirebaseCore

// MARK: - ANA GÖRÜNÜM (DETAY SAYFASI)
struct StudentDetailView: View {
    var student: Student
    @StateObject private var viewModel = StudentDetailViewModel()
    @ObservedObject var adManager: InterstitialAdManager // MainView'den gelen referans (eğer içeride de reklam sayacı lazımsa diye ekli)
    
    @State private var showingAddSheet = false
    @State private var recordToEdit: BehaviorRecord? = nil
    
    @State private var recordToDelete: BehaviorRecord?
    @State private var showingCustomDeleteAlert = false
    
    // Fotoğraf Kontrolü
    @State private var isPhotoPopupShowing = false
    @Namespace private var animation
    
    var body: some View {
        ZStack {
            // --- ANA SAYFA İÇERİĞİ ---
            VStack(spacing: 0) {
                // --- ÜST BİLGİ KARTI ---
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 14) {
                        Button(action: {
                            withAnimation(.spring(response: 0.5, dampingFraction: 0.7)) {
                                isPhotoPopupShowing = true
                            }
                        }) {
                            if let photoUrl = student.photoUrl?.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed), let url = URL(string: photoUrl) {
                                AsyncImage(url: url) { image in
                                    image.resizable().scaledToFill()
                                } placeholder: {
                                    Image(systemName: "person.circle.fill").foregroundColor(.gray)
                                }
                                .frame(width: 72, height: 72)
                                .clipShape(Circle())
                                .matchedGeometryEffect(id: "photoAnimationID", in: animation)
                            } else {
                                Image(systemName: "person.circle.fill")
                                    .resizable()
                                    .foregroundColor(Color.gray.opacity(0.5))
                                    .frame(width: 72, height: 72)
                                    .matchedGeometryEffect(id: "photoAnimationID", in: animation)
                            }
                        }
                        .buttonStyle(PlainButtonStyle())

                        VStack(alignment: .leading, spacing: 4) {
                            Text(student.name ?? "İsimsiz")
                                .font(.system(size: 18, weight: .bold))
                                .foregroundColor(Color(hex: "#202124"))

                            HStack(spacing: 24) {
                                VStack(alignment: .leading) {
                                    Text("Okul Numarası").font(.system(size: 11)).foregroundColor(.gray)
                                    Text(student.studentNo ?? "---")
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundColor(Color(hex: "#202124"))
                                }
                                VStack(alignment: .leading) {
                                    Text("Sınıf").font(.system(size: 11)).foregroundColor(.gray)
                                    Text(student.studentClass ?? "---")
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundColor(Color(hex: "#202124"))
                                }
                            }

                            // Bölüm: kendi satırında
                            VStack(alignment: .leading) {
                                Text("Bölüm").font(.system(size: 11)).foregroundColor(.gray)
                                Text(viewModel.currentStudent?.bolum ?? student.bolum ?? "---")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundColor(Color(hex: "#202124"))
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        Spacer()
                    }

                    HStack {
                        VStack(alignment: .leading) {
                            Text("Olumlu Davranış").font(.system(size: 13, weight: .bold)).foregroundColor(Color(hex: "#202124"))
                            Text("Toplam: \(viewModel.currentStudent?.positiveCount ?? student.positiveCount)")
                                .font(.system(size: 15, weight: .bold)).foregroundColor(Color(hex: "#4CAF50"))
                        }
                        Spacer()
                        VStack(alignment: .leading) {
                            Text("Olumsuz Davranış").font(.system(size: 13, weight: .bold)).foregroundColor(Color(hex: "#202124"))
                            Text("Toplam: \(viewModel.currentStudent?.negativeCount ?? student.negativeCount)")
                                .font(.system(size: 15, weight: .bold)).foregroundColor(Color(hex: "#EF5350"))
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 10)
                .padding(.bottom, 12)
                .background(Color.white)
                
                Divider()
                
                // --- GEÇMİŞ İŞLEMLER LİSTESİ ---
                VStack(alignment: .leading) {
                    Text("Geçmiş İşlemler")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(Color(hex: "#202124"))
                        .padding(.horizontal, 20)
                        .padding(.top, 16)
                    
                    ScrollView {
                        LazyVStack(spacing: 12) {
                            if viewModel.historyList.isEmpty {
                                Text("Henüz davranış kaydı girilmemiş.")
                                    .foregroundColor(.gray)
                                    .padding(.top, 40)
                            } else {
                                ForEach(viewModel.historyList) { record in
                                    HistoryRowView(record: record, onEdit: {
                                        recordToEdit = record
                                        showingAddSheet = true
                                    }, onDelete: {
                                        recordToDelete = record
                                        withAnimation { showingCustomDeleteAlert = true }
                                    })
                                }
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 8)
                        .padding(.bottom, 20)
                    }
                }
                .background(Color(hex: "#F8F9FA"))
                
                VStack {
                    Button(action: {
                        recordToEdit = nil
                        showingAddSheet = true
                    }) {
                        Text("BİLGİ GİRİŞİ")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 55)
                            .background(Color(hex: "#66BB6A"))
                            .cornerRadius(12)
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 10)
                    .padding(.top, 10)
                }
                .background(Color(hex: "#F8F9FA"))
                
                
                
                // --- ÖĞRENCİ DETAY SAYFASI BANNER REKLAMI ---
                // Yayınlarken buradaki ID'yi kendi ÖĞRENCİ DETAY Banner ID'n ile değiştir
                BannerAdView(adUnitID: "xaytt1r35qcwzokl")
                    .frame(maxWidth: .infinity)
                                        .frame(height: 50)
                                        .background(Color(hex: "#F8F9FA"))
                                        .shadow(color: Color.black.opacity(0.05), radius: 3, y: -2)
            }
            .navigationTitle("Öğrenci Bilgileri")
            .navigationBarTitleDisplayMode(.inline)
            
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    InviteCodeButton(studentNo: student.studentNo ?? "")
                }
            }
            
            // --- SİLME ONAY ---
            if showingCustomDeleteAlert {
                ZStack {
                    Color.black.opacity(0.4).edgesIgnoringSafeArea(.all)
                        .onTapGesture { withAnimation { showingCustomDeleteAlert = false } }
                    
                    VStack(spacing: 20) {
                        Image(systemName: "trash.fill").font(.system(size: 40)).foregroundColor(Color(hex: "#E53935")).padding(.top, 10)
                        Text("Kaydı Sil").font(.system(size: 20, weight: .bold)).foregroundColor(Color(hex: "#202124"))
                        Text("Bu davranış kaydını kalıcı olarak silmek istediğinize emin misiniz?").font(.system(size: 15)).foregroundColor(.gray).multilineTextAlignment(.center).padding(.horizontal, 10)
                        
                        HStack(spacing: 12) {
                            Button("İptal") { withAnimation { showingCustomDeleteAlert = false } }
                                .font(.system(size: 16, weight: .bold)).foregroundColor(.gray).frame(maxWidth: .infinity).frame(height: 50).background(Color(hex: "#F1F3F4")).cornerRadius(12)
                            
                            Button("Sil") {
                                if let record = recordToDelete { viewModel.deleteRecord(record: record, studentNo: student.studentNo ?? "") }
                                withAnimation { showingCustomDeleteAlert = false }
                            }
                            .font(.system(size: 16, weight: .bold)).foregroundColor(.white).frame(maxWidth: .infinity).frame(height: 50).background(Color(hex: "#E53935")).cornerRadius(12)
                        }
                    }
                    .padding(24).background(Color.white).cornerRadius(20).shadow(radius: 10).padding(.horizontal, 30)
                }
                .zIndex(1)
            }
            
            // --- FOTOĞRAF POPUP ---
            if isPhotoPopupShowing {
                CentralPhotoPopup(student: student, isPresented: $isPhotoPopupShowing, animation: animation)
                    .edgesIgnoringSafeArea(.all).zIndex(2)
            }
        }
        .onAppear { viewModel.startListening(studentNo: student.studentNo ?? "") }
        .sheet(isPresented: $showingAddSheet) {
            BehaviorInputSheet(student: student, viewModel: viewModel, isPresented: $showingAddSheet, recordToEdit: recordToEdit)
                .presentationDetents([.fraction(0.85)])
        }
    }
}

// MARK: - BİLGİ GİRİŞİ MENÜSÜ
struct BehaviorInputSheet: View {
    var student: Student
    var viewModel: StudentDetailViewModel
    @Binding var isPresented: Bool
    var recordToEdit: BehaviorRecord?
    
    @State private var selectedCategory: String? = nil
    @State private var selectedBehaviors: Set<String> = []
    @State private var isLoading = false
    
    @State private var otherOptionChecked = false
    @State private var otherText = ""
    @FocusState private var isOtherFocused: Bool
    
    @State private var showingAlert = false
    @State private var alertMessage = ""
    
    // MARK: - OLUMLU SEÇENEKLER
        let positiveOptions = [
            "Derse zamanında gelme",
            "Ders araç gereçlerini eksiksiz getirme",
            "Derse aktif katılım ve özen",
            "Atölye / sınıf kurallarına uyma",
            "İş sağlığı ve güvenliği kurallarına uyma",
            "Arkadaşları ve çevreyle olumlu iletişim",
            "Sosyal ve eğitsel faaliyetlere katılım"
        ]
        
        // MARK: - TÜM OLUMSUZ SEÇENEKLER HAVUZU
        let allNegativeOptions = [
            "Ders araç gereci getirmeme",
            "Önlük getirmeme",
            "Kılık kıyafet kurallarına uymama",
            "Derse geç kalma",
            "İzinsiz cep telefonu kullanımı",
            "Dersin / atölyenin huzurunu bozma",
            "Derste uyuma / ilgisizlik",
            "Saygısızca tutum ve davranış",
            "Akran zorbalığı",
            "Kopya çekme",
            "Makyaj",
            "Takı / Aksesuar",
            "Sakal / Tıraşsız"
        ]
        
        // MARK: - CİNSİYETE GÖRE FİLTRELENEN LİSTE
        var filteredNegativeOptions: [String] {
            let isFemale = student.gender?.uppercased() == "K"
            
            return allNegativeOptions.filter { option in
                if isFemale {
                    // Kız öğrencide 'Sakal' gösterilmez
                    return option != "Sakal / Tıraşsız"
                } else {
                    // Erkek öğrencide 'Makyaj' ve 'Takı' gösterilmez
                    return option != "Makyaj" && option != "Takı / Aksesuar"
                }
            }
        }
    
    var currentOptions: [String] {
        if selectedCategory == "Olumlu" {
            return positiveOptions
        } else if selectedCategory == "Olumsuz" {
            return filteredNegativeOptions
        } else {
            return []
        }
    }
    
 
    
    var body: some View {
        VStack(spacing: 0) {
            Capsule()
                .fill(Color.gray.opacity(0.5))
                .frame(width: 40, height: 5)
                .padding(.top, 12)
            
            Text(recordToEdit == nil ? "Öğrenci Bilgi Girişi" : "Kaydı Düzenle")
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(Color(hex: "#202124"))
                .padding(.top, 15)
            
            HStack(spacing: 12) {
                categoryBtn(title: "Olumlu", color: "#43A047")
                categoryBtn(title: "Olumsuz", color: "#E53935")
            }
            .padding(20)
            
            if selectedCategory == nil {
                Spacer()
                Text("Lütfen bir kategori seçin.")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(Color(hex: "#5F6368"))
                Spacer()
            } else {
                ScrollView {
                    VStack(spacing: 10) {
                        ForEach(currentOptions, id: \.self) { opt in
                            rowBtn(title: opt, isSelected: selectedBehaviors.contains(opt)) {
                                if selectedBehaviors.contains(opt) {
                                    selectedBehaviors.remove(opt)
                                } else {
                                    selectedBehaviors.insert(opt)
                                }
                            }
                        }
                        
                        VStack(spacing: 8) {
                            rowBtn(title: "Diğer", isSelected: otherOptionChecked) {
                                withAnimation(.easeOut(duration: 0.2)) {
                                    otherOptionChecked.toggle()
                                    if otherOptionChecked {
                                        isOtherFocused = true
                                    } else {
                                        otherText = ""
                                        isOtherFocused = false
                                    }
                                }
                            }
                            
                            if otherOptionChecked {
                                // Eski TextField yerine bunu yapıştır:
                                TextField("", text: $otherText, prompt: Text("Kısaca açıklayınız...").foregroundColor(.gray))
                                    .focused($isOtherFocused)
                                    .padding()
                                    .background(Color.white)
                                    .cornerRadius(10)
                                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.gray.opacity(0.4)))
                                    .padding(.horizontal, 5)
                                    .foregroundColor(.black)
                                    .transition(.opacity.combined(with: .move(edge: .top)))
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 20)
                }
            }
            
            Button(action: saveAction) {
                ZStack {
                    if isLoading {
                        ProgressView().tint(.white)
                    } else {
                        Text(recordToEdit == nil ? "UYGULA" : "GÜNCELLE")
                            .font(.system(size: 16, weight: .bold))
                    }
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 55)
                .background(selectedCategory == nil ? Color(hex: "#BDC1C6") : Color(hex: "#66BB6A"))
                .cornerRadius(12)
            }
            .disabled(isLoading || selectedCategory == nil)
            .padding(20)
            .background(Color.white.shadow(radius: 1))
        }
        .background(Color(hex: "#F8F9FA"))
        .onAppear(perform: loadData)
        .alert(isPresented: $showingAlert) {
            Alert(
                title: Text("Uyarı"),
                message: Text(alertMessage),
                dismissButton: .default(Text("Tamam"))
            )
        }
    }
    
    private func categoryBtn(title: String, color: String) -> some View {
        Button(action: {
            selectedCategory = title
            selectedBehaviors.removeAll()
            otherOptionChecked = false
            otherText = ""
            isOtherFocused = false
        }) {
            Text(title)
                .fontWeight(.bold)
                .foregroundColor(selectedCategory == title ? .white : Color(hex: color))
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .background(selectedCategory == title ? Color(hex: color) : Color.white)
                .cornerRadius(12)
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(hex: color), lineWidth: 1.5))
        }
        .buttonStyle(PlainButtonStyle())
    }
    
    private func rowBtn(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title)
                    .font(.system(size: 15))
                    .foregroundColor(Color(hex: "#202124"))
                Spacer()
                Image(systemName: isSelected ? "checkmark.square.fill" : "square")
                    .foregroundColor(isSelected ? (selectedCategory == "Olumlu" ? .green : .red) : Color(hex: "#BDC1C6"))
                    .font(.system(size: 22))
            }
            .padding()
            .background(Color.white)
            .cornerRadius(12)
            .shadow(color: Color.black.opacity(0.04), radius: 2)
        }
        .buttonStyle(PlainButtonStyle())
    }

    private func loadData() {
        if let edit = recordToEdit {
            selectedCategory = edit.category
            let standard = positiveOptions + allNegativeOptions
            for b in edit.behaviors ?? [] {
                if standard.contains(b) { selectedBehaviors.insert(b) }
                else {
                    otherOptionChecked = true
                    otherText = b
                }
            }
        }
    }

    private func saveAction() {
        guard let cat = selectedCategory else { return }
        
        if otherOptionChecked && otherText.trimmingCharacters(in: .whitespaces).isEmpty {
            alertMessage = "Lütfen 'Diğer' seçeneği için kısa bir açıklama girin."
            showingAlert = true
            return
        }
        
        if selectedBehaviors.isEmpty && !otherOptionChecked {
            alertMessage = "Lütfen en az bir davranış seçin."
            showingAlert = true
            return
        }
        
        isLoading = true
        var final = Array(selectedBehaviors)
        
        if otherOptionChecked {
            final.append(otherText.trimmingCharacters(in: .whitespaces))
        }
        
        viewModel.updateOrSave(record: recordToEdit, student: student, category: cat, behaviors: final) {
            isLoading = false
            isPresented = false
        }
    }
}

// MARK: - DİĞER BİLEŞENLER
struct CentralPhotoPopup: View {
    var student: Student; @Binding var isPresented: Bool; var animation: Namespace.ID
    var body: some View {
        ZStack {
            Color.black.opacity(0.6).edgesIgnoringSafeArea(.all).onTapGesture { withAnimation { isPresented = false } }
            VStack {
                ZStack(alignment: .topTrailing) {
                    if let urlStr = student.photoUrl?.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed), let url = URL(string: urlStr) {
                        AsyncImage(url: url) { img in img.resizable().scaledToFill() } placeholder: { ProgressView() }
                            .frame(width: 250, height: 250).clipShape(Circle()).overlay(Circle().stroke(Color.white, lineWidth: 4)).shadow(radius: 10)
                            .matchedGeometryEffect(id: "photoAnimationID", in: animation)
                    } else {
                        Image(systemName: "person.circle.fill").resizable().foregroundColor(.gray).frame(width: 250, height: 250).clipShape(Circle()).overlay(Circle().stroke(Color.white, lineWidth: 4))
                            .matchedGeometryEffect(id: "photoAnimationID", in: animation)
                    }
                    Button(action: { withAnimation { isPresented = false } }) {
                        Image(systemName: "xmark.circle.fill").font(.system(size: 30)).foregroundColor(.white).background(Circle().fill(Color.black.opacity(0.5)))
                    }.offset(x: 10, y: -10)
                }
            }
        }
    }
}

struct HistoryRowView: View {
    var record: BehaviorRecord; var onEdit: () -> Void; var onDelete: () -> Void
    let currentEmail = Auth.auth().currentUser?.email
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(record.formattedDate).font(.system(size: 11)).foregroundColor(.gray)
                Text(record.category ?? "").font(.system(size: 12, weight: .bold)).foregroundColor(record.category == "Olumlu" ? .green : .red)
                Text(record.behaviors?.joined(separator: ", ") ?? "").font(.system(size: 15, weight: .bold)).foregroundColor(.black)
                Text("Öğretmen: \(record.teacherName ?? "")").font(.system(size: 12)).foregroundColor(.blue)
            }
            Spacer()
            if record.teacherEmail == currentEmail {
                HStack(spacing: 8) {
                    Button(action: onEdit) { Image(systemName: "pencil").foregroundColor(.green).padding(8).background(Color.green.opacity(0.1)).clipShape(Circle()) }
                    Button(action: onDelete) { Image(systemName: "trash.fill").foregroundColor(.red).padding(8).background(Color.red.opacity(0.1)).clipShape(Circle()) }
                }
            }
        }
        .padding(16)
        .background(record.category == "Olumlu" ? Color(hex: "#E8F5E9") : Color(hex: "#FFEBEE"))
        .cornerRadius(12)
    }
}

struct SubtleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.85 : 1.0)
            .scaleEffect(configuration.isPressed ? 0.98 : 1.0)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}


struct InviteCodeButton: View {
    let studentNo: String
    @State private var message = ""
    @State private var shareText = ""
    @State private var showing = false

    var body: some View {
        if Auth.auth().currentUser?.email?.lowercased() == "bilisim@bilisim.com" {
            Button(action: create) {
                Image(systemName: "person.badge.key.fill")
            }
                .alert("Davet Kodu", isPresented: $showing) {
                    if !shareText.isEmpty {
                        Button("Kopyala") {
                            UIPasteboard.general.string = shareText
                        }
                    }
                    Button("Tamam", role: .cancel) {}
                } message: {
                    Text(message)
                }
        }
    }

    private func create() {
        let schoolID = UserDefaults.standard.string(forKey: "schoolID") ?? ""
        guard !schoolID.isEmpty, !studentNo.isEmpty else { return }
        let letters = "ABCDEFGHJKMNPQRSTUVWXYZ23456789"
        let code = String((0..<8).map { _ in letters.randomElement()! })
        let expires = Date().addingTimeInterval(90 * 24 * 60 * 60)

        Firestore.firestore().collection("Schools").document(schoolID)
            .collection("InviteCodes").document(code)
            .setData(["studentNo": studentNo, "expiresAt": Timestamp(date: expires)]) { error in
                if let error = error {
                    shareText = ""
                    message = "Hata: \(error.localizedDescription)"
                } else {
                    shareText = inviteShareText(schoolID: schoolID, inviteCode: code)
                    UIPasteboard.general.string = shareText
                    message = """
                    Okul Kodu: \(schoolID)
                    Davet Kodu: \(code)

                    Veli kaydı:
                    1. eDavranış uygulamasını açın.
                    2. VELİ GİRİŞİ'ne dokunun.
                    3. İlk kez giriyorum (davet kodum var) seçeneğine dokunun.
                    4. E-posta, Şifre, Okul Kodu ve Davet Kodu alanlarını doldurun.
                    5. HESAP OLUŞTUR'a dokunun.

                    Kopyalandı. 90 gün geçerli, tek kullanımlık.
                    """
                }
                showing = true
            }
    }

    private func inviteShareText(schoolID: String, inviteCode: String) -> String {
        """
        eDavranış veli kaydı

        Okul Kodu: \(schoolID)
        Davet Kodu: \(inviteCode)

        Kayıt için:
        1. eDavranış uygulamasını açın.
        2. VELİ GİRİŞİ'ne dokunun.
        3. İlk kez giriyorum (davet kodum var) seçeneğine dokunun.
        4. E-posta, Şifre, Okul Kodu ve Davet Kodu alanlarını doldurun.
        5. HESAP OLUŞTUR'a dokunun.

        Davet kodu 90 gün geçerlidir ve bir kez kullanılır.
        """
    }
}
