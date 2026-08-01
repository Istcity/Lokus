#!/usr/bin/env python3
"""
DEPRECATED — Yasal uyumluluk nedeniyle devre dışı.

Portal sitelerinden (sahibinden.com, emlakjet.com) otomatik ilan taraması
kullanım şartlarına aykırıdır ve Lokus'ta desteklenmez.

Yasal fiyat kaynakları:
  - TCMB EVDS (Scripts/sync_tcmb_prices.py)
  - Belediye rayiç cetveli (Scripts/generate_municipal_rayic.py)
  - Yerleşim referansları (Scripts/generate_settlement_reference_prices.py)

Güncel piyasa fiyatı: uygulama içindeki "Piyasa Karşılaştırma" deep linkleri
(kullanıcı kendi tarayıcısında arama yapar).
"""

import sys

if __name__ == "__main__":
    print(__doc__)
    sys.exit(1)
