// Genere a partir de backend/database/data/catalogue-vitrine.php (photos Wikimedia Commons detourees).

export interface CreditPhoto {
  produit: string;
  nom: string;
  auteur: string;
  licence: string;
  licenceUrl: string;
  source: string;
  miniature: string;
}

export const CREDITS_PHOTOS: CreditPhoto[] = [
  {
    "produit": "hp-elitebook-840-g8",
    "nom": "HP EliteBook 840 G8 14\"",
    "auteur": "Infinatious",
    "licence": "CC BY-SA 4.0",
    "licenceUrl": "https://creativecommons.org/licenses/by-sa/4.0",
    "source": "https://commons.wikimedia.org/wiki/File:HP_EliteBook_840_G8.png",
    "miniature": "/produits/hp-elitebook-840-g8-500.webp"
  },
  {
    "produit": "asus-tuf-gaming-a16",
    "nom": "ASUS TUF Gaming A16",
    "auteur": "HuangWending18072009",
    "licence": "CC0",
    "licenceUrl": "http://creativecommons.org/publicdomain/zero/1.0/deed.en",
    "source": "https://commons.wikimedia.org/wiki/File:ASUS_TUF_Gaming_5_Pro_Laptop.jpg",
    "miniature": "/produits/asus-tuf-gaming-a16-500.webp"
  },
  {
    "produit": "apple-macbook-air-13-m4",
    "nom": "Apple MacBook Air 13\" M4",
    "auteur": "メイド理世",
    "licence": "CC BY-SA 4.0",
    "licenceUrl": "https://creativecommons.org/licenses/by-sa/4.0",
    "source": "https://commons.wikimedia.org/wiki/File:MacBook_Air_(A2681)_Interface.jpg",
    "miniature": "/produits/apple-macbook-air-13-m4-500.webp"
  },
  {
    "produit": "dell-optiplex-3060-sff",
    "nom": "Dell OptiPlex 3060 SFF",
    "auteur": "TheDragonFire300",
    "licence": "CC BY 4.0",
    "licenceUrl": "https://creativecommons.org/licenses/by/4.0",
    "source": "https://commons.wikimedia.org/wiki/File:Dell_OptiPlex_3060_SFF.jpg",
    "miniature": "/produits/dell-optiplex-3060-sff-500.webp"
  },
  {
    "produit": "apple-mac-mini-m4",
    "nom": "Apple Mac mini M4",
    "auteur": "Seasider53",
    "licence": "CC BY 4.0",
    "licenceUrl": "https://creativecommons.org/licenses/by/4.0",
    "source": "https://commons.wikimedia.org/wiki/File:Mac_mini_2024_(cropped).jpg",
    "miniature": "/produits/apple-mac-mini-m4-500.webp"
  },
  {
    "produit": "apple-imac-24-m4",
    "nom": "Apple iMac 24\" M4",
    "auteur": "Seasider53",
    "licence": "CC BY 4.0",
    "licenceUrl": "https://creativecommons.org/licenses/by/4.0",
    "source": "https://commons.wikimedia.org/wiki/File:IMac_M4_2024_2_(cropped).jpg",
    "miniature": "/produits/apple-imac-24-m4-500.webp"
  },
  {
    "produit": "amd-ryzen-7-9800x3d",
    "nom": "Processeur AMD Ryzen 7 9800X3D",
    "auteur": "ZMASLO",
    "licence": "CC BY 3.0",
    "licenceUrl": "https://creativecommons.org/licenses/by/3.0",
    "source": "https://commons.wikimedia.org/wiki/File:Video_zum_AMD_Ryzen_7_9800X3D_(ZMASLO)_30.png",
    "miniature": "/produits/amd-ryzen-7-9800x3d-500.webp"
  },
  {
    "produit": "kingston-fury-impact-ddr5-32-go",
    "nom": "Kingston FURY Impact DDR5 32 Go SO-DIMM",
    "auteur": "ITEagle Europe - Sebastiaan Broekhoven",
    "licence": "CC BY-SA 4.0",
    "licenceUrl": "https://creativecommons.org/licenses/by-sa/4.0",
    "source": "https://commons.wikimedia.org/wiki/File:Kingston_FURY_Impact_DDR5_SO-DIMM_Laptop_Memory_32GB_Module_-_front_view.jpg",
    "miniature": "/produits/kingston-fury-impact-ddr5-32-go-500.webp"
  },
  {
    "produit": "nvidia-geforce-rtx-5080-founders-edition",
    "nom": "NVIDIA GeForce RTX 5080 Founders Edition 16 Go",
    "auteur": "极客湾Geekerwan",
    "licence": "CC BY 3.0",
    "licenceUrl": "https://creativecommons.org/licenses/by/3.0",
    "source": "https://commons.wikimedia.org/wiki/File:RTX_5080_FE%E9%A6%96%E5%8F%91%E8%AF%84%E6%B5%8B%EF%BC%9A%E8%B5%9B%E5%8D%9A%E5%B7%A5%E8%89%BA%E5%93%81_(2160p_60fps_VP9-128kbit_AAC)-00.02.11.124.png",
    "miniature": "/produits/nvidia-geforce-rtx-5080-founders-edition-500.webp"
  },
  {
    "produit": "keychron-k8-clavier-mecanique-sans-fil",
    "nom": "Clavier mécanique Keychron K8 sans fil",
    "auteur": "Triple-green",
    "licence": "CC BY 2.0",
    "licenceUrl": "https://creativecommons.org/licenses/by/2.0",
    "source": "https://commons.wikimedia.org/wiki/File:Keychron_K8_Non-Backlight_Wireless_Mechanical_Keyboard_-_52766711146_(cropped).jpg",
    "miniature": "/produits/keychron-k8-clavier-mecanique-sans-fil-500.webp"
  },
  {
    "produit": "benq-sw2700pt-27-qhd",
    "nom": "Écran BenQ SW2700PT 27\" QHD",
    "auteur": "TAKA@P.P.R.S",
    "licence": "CC BY-SA 2.0",
    "licenceUrl": "https://creativecommons.org/licenses/by-sa/2.0",
    "source": "https://commons.wikimedia.org/wiki/File:BenQ_SW2700PT-42_(30482110015).jpg",
    "miniature": "/produits/benq-sw2700pt-27-qhd-500.webp"
  },
  {
    "produit": "logitech-mx-master-3s",
    "nom": "Souris Logitech MX Master 3S",
    "auteur": "Hayden Schiff",
    "licence": "CC BY 4.0",
    "licenceUrl": "https://creativecommons.org/licenses/by/4.0",
    "source": "https://commons.wikimedia.org/wiki/File:Logitech_MX_Master_3S_HS10.jpg",
    "miniature": "/produits/logitech-mx-master-3s-500.webp"
  },
  {
    "produit": "sandisk-ultra-flair-128-go",
    "nom": "Clé USB SanDisk Ultra Flair 128 Go",
    "auteur": "ScienceOS",
    "licence": "CC BY 4.0",
    "licenceUrl": "https://creativecommons.org/licenses/by/4.0",
    "source": "https://commons.wikimedia.org/wiki/File:SanDisk_Ultra_Flair_128GB_(Front).jpg",
    "miniature": "/produits/sandisk-ultra-flair-128-go-500.webp"
  },
  {
    "produit": "samsung-t7-shield-2-to",
    "nom": "SSD externe Samsung T7 Shield 2 To",
    "auteur": "Dinkun Chen",
    "licence": "CC BY-SA 4.0",
    "licenceUrl": "https://creativecommons.org/licenses/by-sa/4.0",
    "source": "https://commons.wikimedia.org/wiki/File:SAMSUNG_PROTABLE_SSD_T7_SHIELD_4TB_FRONT_SIDE.jpg",
    "miniature": "/produits/samsung-t7-shield-2-to-500.webp"
  },
  {
    "produit": "samsung-990-pro-4-to-nvme",
    "nom": "SSD Samsung 990 PRO 4 To NVMe",
    "auteur": "PantheraLeo1359531",
    "licence": "CC BY 4.0",
    "licenceUrl": "https://creativecommons.org/licenses/by/4.0",
    "source": "https://commons.wikimedia.org/wiki/File:Samsung_MZ-V9P4T0_(Samsung_990_PRO_4TB)_20250226_002.png",
    "miniature": "/produits/samsung-990-pro-4-to-nvme-500.webp"
  },
  {
    "produit": "tp-link-archer-be9700-wi-fi-7",
    "nom": "Routeur TP-Link Archer BE9700 Wi-Fi 7",
    "auteur": "TaurusEmerald",
    "licence": "CC BY-SA 4.0",
    "licenceUrl": "https://creativecommons.org/licenses/by-sa/4.0",
    "source": "https://commons.wikimedia.org/wiki/File:TP-Link_Archer_BE9700_Tri-band_Wi-Fi_7_Router.jpg",
    "miniature": "/produits/tp-link-archer-be9700-wi-fi-7-500.webp"
  },
  {
    "produit": "netgear-gs108-switch-8-ports-gigabit",
    "nom": "Switch Netgear GS108 8 ports Gigabit",
    "auteur": "Zuzu",
    "licence": "CC BY-SA 3.0",
    "licenceUrl": "https://creativecommons.org/licenses/by-sa/3.0",
    "source": "https://commons.wikimedia.org/wiki/File:Netgear_ProSafe_8_Port_Gigabit_Switch_GS108_front.jpeg",
    "miniature": "/produits/netgear-gs108-switch-8-ports-gigabit-500.webp"
  },
  {
    "produit": "cable-ethernet-cat6-10-m",
    "nom": "Câble Ethernet RJ45 Cat6 10 m",
    "auteur": "Wikideas1",
    "licence": "CC0",
    "licenceUrl": "http://creativecommons.org/publicdomain/zero/1.0/deed.en",
    "source": "https://commons.wikimedia.org/wiki/File:Ethernet_connector.webp",
    "miniature": "/produits/cable-ethernet-cat6-10-m-500.webp"
  },
  {
    "produit": "sacoche-cuir-ordinateur-156",
    "nom": "Sacoche en cuir pour ordinateur 15,6\"",
    "auteur": "Handicraft Villa",
    "licence": "CC BY-SA 4.0",
    "licenceUrl": "https://creativecommons.org/licenses/by-sa/4.0",
    "source": "https://commons.wikimedia.org/wiki/File:LEATHER_LAPTOP_BAG_-_HANDICRAFT_VILLA.png",
    "miniature": "/produits/sacoche-cuir-ordinateur-156-500.webp"
  },
  {
    "produit": "apple-airpods-pro-2",
    "nom": "Apple AirPods Pro 2 (USB-C)",
    "auteur": "Hajoon0102",
    "licence": "CC BY-SA 4.0",
    "licenceUrl": "https://creativecommons.org/licenses/by-sa/4.0",
    "source": "https://commons.wikimedia.org/wiki/File:AirPods_Pro_(2nd_generation).jpg",
    "miniature": "/produits/apple-airpods-pro-2-500.webp"
  },
  {
    "produit": "cable-usb-c-vers-usb-c-100-w-2-m",
    "nom": "Câble USB-A vers USB-C 2 m",
    "auteur": "Fructibus",
    "licence": "CC0",
    "licenceUrl": "http://creativecommons.org/publicdomain/zero/1.0/deed.en",
    "source": "https://commons.wikimedia.org/wiki/File:USB-C_cable_2017_A.jpg",
    "miniature": "/produits/cable-usb-c-vers-usb-c-100-w-2-m-500.webp"
  },
  {
    "produit": "samsung-galaxy-s24-ultra-256-go",
    "nom": "Samsung Galaxy S24 Ultra 256 Go",
    "auteur": "FarihF10",
    "licence": "CC BY-SA 4.0",
    "licenceUrl": "https://creativecommons.org/licenses/by-sa/4.0",
    "source": "https://commons.wikimedia.org/wiki/File:Samsung_S24_Ultra_Phone.png",
    "miniature": "/produits/samsung-galaxy-s24-ultra-256-go-500.webp"
  },
  {
    "produit": "apple-ipad-pro-13-m4",
    "nom": "Apple iPad Pro 13\" M4 + Magic Keyboard",
    "auteur": "メイド理世",
    "licence": "CC BY-SA 4.0",
    "licenceUrl": "https://creativecommons.org/licenses/by-sa/4.0",
    "source": "https://commons.wikimedia.org/wiki/File:About_iPad_Pro_13-inch_(M4).jpg",
    "miniature": "/produits/apple-ipad-pro-13-m4-500.webp"
  },
  {
    "produit": "xiaomi-redmi-note-14-pro-plus",
    "nom": "Xiaomi Redmi Note 14 Pro+ 5G 256 Go",
    "auteur": "GVZpedia",
    "licence": "CC BY-SA 4.0",
    "licenceUrl": "https://creativecommons.org/licenses/by-sa/4.0",
    "source": "https://commons.wikimedia.org/wiki/File:Redmi_Note_14_Pro_Plus_Xiaomi_Store.jpg",
    "miniature": "/produits/xiaomi-redmi-note-14-pro-plus-500.webp"
  }
];
