# Lokus site (GitHub Pages)

Statik destek / pazarlama / gizlilik sitesi.

## Yerel önizleme

```bash
cd lokussite
python3 -m http.server 8080
# http://127.0.0.1:8080
```

## GitHub Pages’e yayınlama (YolSafe tarzı)

Hedef URL: `https://istcity.github.io/lokussite/`

### 1) Yeni repo oluştur

```bash
cd /Users/sinan/Projects/Lokus/lokussite
git init
git add .
git commit -m "Lokus destek ve gizlilik sitesi"
gh repo create Istcity/lokussite --public --source=. --remote=origin --push
```

### 2) Pages aç

GitHub → `Istcity/lokussite` → **Settings** → **Pages**  
- Source: **Deploy from a branch**  
- Branch: `main` / `/ (root)` → Save  

Birkaç dakika sonra:
- Marketing URL: `https://istcity.github.io/lokussite/`
- Support URL: `https://istcity.github.io/lokussite/support.html`
- Privacy URL: `https://istcity.github.io/lokussite/privacy.html`

### 3) App Store Connect

| Alan | Değer |
|------|--------|
| Support URL | https://istcity.github.io/lokussite/support.html |
| Marketing URL | https://istcity.github.io/lokussite/ |
| Privacy Policy URL | https://istcity.github.io/lokussite/privacy.html |

### 4) Düzenlemen gerekenler

- App Store uygulama linki (uygulama ID’si alındığında `index.html`)
