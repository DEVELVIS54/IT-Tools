// Genere a partir de la selection Wikimedia Commons (voir backend/database/data/photos-produits.php).

export interface CreditPhoto {
  produit: string;
  auteur: string;
  licence: string;
  licenceUrl: string;
  source: string;
  miniature: string;
}

export const CREDITS_PHOTOS: CreditPhoto[] = [
  {
    "produit": "cable-usb-c-vers-usb-c-2-m",
    "auteur": "Fructibus",
    "licence": "CC0",
    "licenceUrl": "http://creativecommons.org/publicdomain/zero/1.0/deed.en",
    "source": "https://commons.wikimedia.org/wiki/File:USB-C_cable_2017_A.jpg",
    "miniature": "https://thumb.wikimedia.org/wikipedia/commons/thumb/c/c3/USB-C_cable_2017_A.jpg/500px-USB-C_cable_2017_A.jpg"
  },
  {
    "produit": "chargeur-voltis-usb-c-65-w-gan",
    "auteur": "Qurren",
    "licence": "CC BY-SA 4.0",
    "licenceUrl": "https://creativecommons.org/licenses/by-sa/4.0",
    "source": "https://commons.wikimedia.org/wiki/File:Lazos_GaN_Charger_30W_L-AC-G30.jpg",
    "miniature": "https://thumb.wikimedia.org/wikipedia/commons/thumb/d/d3/Lazos_GaN_Charger_30W_L-AC-G30.jpg/500px-Lazos_GaN_Charger_30W_L-AC-G30.jpg"
  },
  {
    "produit": "sacoche-zenkey-156",
    "auteur": "Handicraft Villa",
    "licence": "CC BY-SA 4.0",
    "licenceUrl": "https://creativecommons.org/licenses/by-sa/4.0",
    "source": "https://commons.wikimedia.org/wiki/File:LEATHER_LAPTOP_BAG_-_HANDICRAFT_VILLA.png",
    "miniature": "https://thumb.wikimedia.org/wikipedia/commons/thumb/3/32/LEATHER_LAPTOP_BAG_-_HANDICRAFT_VILLA.png/500px-LEATHER_LAPTOP_BAG_-_HANDICRAFT_VILLA.png"
  },
  {
    "produit": "carte-graphique-orbix-8-go",
    "auteur": "Jacek Halicki",
    "licence": "CC BY-SA 4.0",
    "licenceUrl": "https://creativecommons.org/licenses/by-sa/4.0",
    "source": "https://commons.wikimedia.org/wiki/File:2023_MSI_GeForce_RTX_2080_Gaming_X_Trio_(5).jpg",
    "miniature": "https://thumb.wikimedia.org/wikipedia/commons/thumb/e/e6/2023_MSI_GeForce_RTX_2080_Gaming_X_Trio_%285%29.jpg/500px-2023_MSI_GeForce_RTX_2080_Gaming_X_Trio_%285%29.jpg"
  },
  {
    "produit": "memoire-voltis-ddr5-32-go-2-x-16",
    "auteur": "ITEagle Europe - Sebastiaan Broekhoven",
    "licence": "CC BY-SA 4.0",
    "licenceUrl": "https://creativecommons.org/licenses/by-sa/4.0",
    "source": "https://commons.wikimedia.org/wiki/File:TWSC_8GB_DDR5-4800_SO-DIMM_memory_module_-_rear_view.jpg",
    "miniature": "https://thumb.wikimedia.org/wikipedia/commons/thumb/e/e6/TWSC_8GB_DDR5-4800_SO-DIMM_memory_module_-_rear_view.jpg/500px-TWSC_8GB_DDR5-4800_SO-DIMM_memory_module_-_rear_view.jpg"
  },
  {
    "produit": "processeur-kyron-r7-8-coeurs",
    "auteur": "Intel in Deutschland",
    "licence": "CC BY-SA 2.0",
    "licenceUrl": "https://creativecommons.org/licenses/by-sa/2.0",
    "source": "https://commons.wikimedia.org/wiki/File:4th_Generation_Intel%C2%AE_Core%E2%84%A2_i7_Processor_Front_and_Back.jpg",
    "miniature": "https://thumb.wikimedia.org/wikipedia/commons/thumb/5/5a/4th_Generation_Intel%C2%AE_Core%E2%84%A2_i7_Processor_Front_and_Back.jpg/500px-4th_Generation_Intel%C2%AE_Core%E2%84%A2_i7_Processor_Front_and_Back.jpg"
  },
  {
    "produit": "lumio-one-24-tout-en-un",
    "auteur": "This image has been made by Matthieu Riegler (User:Kyro) and released under the ",
    "licence": "CC BY 3.0",
    "licenceUrl": "https://creativecommons.org/licenses/by/3.0",
    "source": "https://commons.wikimedia.org/wiki/File:Imac_16-9.png",
    "miniature": "https://thumb.wikimedia.org/wikipedia/commons/thumb/e/e8/Imac_16-9.png/500px-Imac_16-9.png"
  },
  {
    "produit": "novatek-mini-pc-n5",
    "auteur": "Laserlicht",
    "licence": "CC BY-SA 4.0",
    "licenceUrl": "https://creativecommons.org/licenses/by-sa/4.0",
    "source": "https://commons.wikimedia.org/wiki/File:Intel_NUC8.jpg",
    "miniature": "https://thumb.wikimedia.org/wikipedia/commons/thumb/4/45/Intel_NUC8.jpg/500px-Intel_NUC8.jpg"
  },
  {
    "produit": "orbix-tower-pro",
    "auteur": "Jacek Halicki",
    "licence": "CC BY-SA 4.0",
    "licenceUrl": "https://creativecommons.org/licenses/by-sa/4.0",
    "source": "https://commons.wikimedia.org/wiki/File:2018_Komputer_PC_03.jpg",
    "miniature": "https://thumb.wikimedia.org/wikipedia/commons/thumb/0/06/2018_Komputer_PC_03.jpg/500px-2018_Komputer_PC_03.jpg"
  },
  {
    "produit": "pixelis-book-13-etudiant",
    "auteur": "PantheraLeo1359531",
    "licence": "CC BY 4.0",
    "licenceUrl": "https://creativecommons.org/licenses/by/4.0",
    "source": "https://commons.wikimedia.org/wiki/File:Laptop_der_Marke_exone_go_20240203_HOF06886_RAW-Export_000276.png",
    "miniature": "https://thumb.wikimedia.org/wikipedia/commons/thumb/a/a9/Laptop_der_Marke_exone_go_20240203_HOF06886_RAW-Export_000276.png/500px-Laptop_der_Marke_exone_go_20240203_HOF06886_RAW-Export_000276.png"
  },
  {
    "produit": "kyron-strike-15-gaming",
    "auteur": "Kurt Kaiser",
    "licence": "CC0",
    "licenceUrl": "http://creativecommons.org/publicdomain/zero/1.0/deed.en",
    "source": "https://commons.wikimedia.org/wiki/File:MSI_Gaming_Laptop_on_wood_floor.jpg",
    "miniature": "https://thumb.wikimedia.org/wikipedia/commons/thumb/c/c9/MSI_Gaming_Laptop_on_wood_floor.jpg/500px-MSI_Gaming_Laptop_on_wood_floor.jpg"
  },
  {
    "produit": "novatek-air-14",
    "auteur": "Intel Free Press",
    "licence": "CC BY 2.0",
    "licenceUrl": "https://creativecommons.org/licenses/by/2.0",
    "source": "https://commons.wikimedia.org/wiki/File:Asus_x21_ultrabook.jpg",
    "miniature": "https://thumb.wikimedia.org/wikipedia/commons/thumb/5/53/Asus_x21_ultrabook.jpg/500px-Asus_x21_ultrabook.jpg"
  },
  {
    "produit": "casque-voltis-pulse-sans-fil",
    "auteur": "No machine-readable author provided. PJ assumed (based on copyright claims).",
    "licence": "CC BY-SA 3.0",
    "licenceUrl": "http://creativecommons.org/licenses/by-sa/3.0/",
    "source": "https://commons.wikimedia.org/wiki/File:Headphones_1.jpg",
    "miniature": "https://thumb.wikimedia.org/wikipedia/commons/thumb/4/40/Headphones_1.jpg/500px-Headphones_1.jpg"
  },
  {
    "produit": "ecran-pixelis-27-qhd",
    "auteur": "florisla from Mechelen, Belgium",
    "licence": "CC BY-SA 2.0",
    "licenceUrl": "https://creativecommons.org/licenses/by-sa/2.0",
    "source": "https://commons.wikimedia.org/wiki/File:LG_L194WT-SF_LCD_monitor.jpg",
    "miniature": "https://thumb.wikimedia.org/wikipedia/commons/thumb/7/7e/LG_L194WT-SF_LCD_monitor.jpg/500px-LG_L194WT-SF_LCD_monitor.jpg"
  },
  {
    "produit": "clavier-mecanique-zenkey-k87",
    "auteur": "Will Arrington",
    "licence": "CC BY-SA 4.0",
    "licenceUrl": "https://creativecommons.org/licenses/by-sa/4.0",
    "source": "https://commons.wikimedia.org/wiki/File:NeXT_Keyboard_Command_Key.jpg",
    "miniature": "https://thumb.wikimedia.org/wikipedia/commons/thumb/e/e0/NeXT_Keyboard_Command_Key.jpg/500px-NeXT_Keyboard_Command_Key.jpg"
  },
  {
    "produit": "cable-ethernet-cat6-voltis-10-m",
    "auteur": "Wikideas1",
    "licence": "CC0",
    "licenceUrl": "http://creativecommons.org/publicdomain/zero/1.0/deed.en",
    "source": "https://commons.wikimedia.org/wiki/File:Ethernet_connector.webp",
    "miniature": "https://thumb.wikimedia.org/wikipedia/commons/thumb/5/55/Ethernet_connector.webp/500px-Ethernet_connector.webp"
  },
  {
    "produit": "switch-sahel-tech-8-ports-gigabit",
    "auteur": "RAIL P (RAIL.PHOTOGRAPHY)",
    "licence": "CC0",
    "licenceUrl": "http://creativecommons.org/publicdomain/zero/1.0/deed.en",
    "source": "https://commons.wikimedia.org/wiki/File:Raspberry_Pi_4_on_a_network_switch.jpg",
    "miniature": "https://thumb.wikimedia.org/wikipedia/commons/thumb/3/38/Raspberry_Pi_4_on_a_network_switch.jpg/500px-Raspberry_Pi_4_on_a_network_switch.jpg"
  },
  {
    "produit": "routeur-wi-fi-6-lumio-ax3000",
    "auteur": "Marie-Lan Nguyen",
    "licence": "CC BY 2.5",
    "licenceUrl": "https://creativecommons.org/licenses/by/2.5",
    "source": "https://commons.wikimedia.org/wiki/File:Netgear_N300_wireless_router_n02.jpg",
    "miniature": "https://thumb.wikimedia.org/wikipedia/commons/thumb/b/bb/Netgear_N300_wireless_router_n02.jpg/500px-Netgear_N300_wireless_router_n02.jpg"
  },
  {
    "produit": "disque-dur-externe-novatek-2-to",
    "auteur": "Editor182 (talk)",
    "licence": "Public domain",
    "licenceUrl": "",
    "source": "https://commons.wikimedia.org/wiki/File:Toshiba_1_TB_External_USB_Hard_Drive.jpg",
    "miniature": "https://thumb.wikimedia.org/wikipedia/commons/thumb/9/91/Toshiba_1_TB_External_USB_Hard_Drive.jpg/500px-Toshiba_1_TB_External_USB_Hard_Drive.jpg"
  },
  {
    "produit": "disque-ssd-externe-orbix-1-to",
    "auteur": "D-Kuru",
    "licence": "CC BY-SA 3.0 at",
    "licenceUrl": "https://creativecommons.org/licenses/by-sa/3.0/at/deed.en",
    "source": "https://commons.wikimedia.org/wiki/File:Samsung_SSD_840_EVO-front_right_PNr%C2%B00419.jpg",
    "miniature": "https://thumb.wikimedia.org/wikipedia/commons/thumb/b/b7/Samsung_SSD_840_EVO-front_right_PNr%C2%B00419.jpg/500px-Samsung_SSD_840_EVO-front_right_PNr%C2%B00419.jpg"
  },
  {
    "produit": "cle-usb-sahel-tech-128-go",
    "auteur": "Evan-Amos",
    "licence": "Public domain",
    "licenceUrl": "",
    "source": "https://commons.wikimedia.org/wiki/File:SanDisk-Cruzer-USB-4GB-ThumbDrive.jpg",
    "miniature": "https://thumb.wikimedia.org/wikipedia/commons/thumb/1/17/SanDisk-Cruzer-USB-4GB-ThumbDrive.jpg/500px-SanDisk-Cruzer-USB-4GB-ThumbDrive.jpg"
  },
  {
    "produit": "smartphone-kyron-a5-64-go",
    "auteur": "Acabashi",
    "licence": "CC BY-SA 4.0",
    "licenceUrl": "https://creativecommons.org/licenses/by-sa/4.0",
    "source": "https://commons.wikimedia.org/wiki/File:Blackview_A60_Smartphone_Android_mobile_phone_and_folio_case.jpg",
    "miniature": "https://thumb.wikimedia.org/wikipedia/commons/thumb/b/be/Blackview_A60_Smartphone_Android_mobile_phone_and_folio_case.jpg/500px-Blackview_A60_Smartphone_Android_mobile_phone_and_folio_case.jpg"
  },
  {
    "produit": "tablette-lumio-tab-11",
    "auteur": "Raimond Spekking",
    "licence": "CC BY-SA 4.0",
    "licenceUrl": "https://creativecommons.org/licenses/by-sa/4.0",
    "source": "https://commons.wikimedia.org/wiki/File:IPad_4,_model_A1458-0869.jpg",
    "miniature": "https://thumb.wikimedia.org/wikipedia/commons/thumb/b/b9/IPad_4%2C_model_A1458-0869.jpg/500px-IPad_4%2C_model_A1458-0869.jpg"
  },
  {
    "produit": "smartphone-pixelis-s9-128-go",
    "auteur": "彭嘉傑",
    "licence": "CC BY 2.5",
    "licenceUrl": "https://creativecommons.org/licenses/by/2.5",
    "source": "https://commons.wikimedia.org/wiki/File:Samsung_Galaxy_S.jpg",
    "miniature": "https://thumb.wikimedia.org/wikipedia/commons/thumb/2/2b/Samsung_Galaxy_S.jpg/500px-Samsung_Galaxy_S.jpg"
  }
];
