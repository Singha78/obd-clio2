import Foundation

// Fichier généré par tools/gen_dtc_table.py – ne pas modifier à la main.
// Descriptions françaises des codes défaut génériques (SAE J2012 / ISO 15031-6).

extension DTCDatabase {
    static let rawTable = """
C0035|Capteur de vitesse de roue avant gauche – circuit
C0040|Capteur de vitesse de roue avant droite – circuit
C0045|Capteur de vitesse de roue arrière gauche – circuit
C0050|Capteur de vitesse de roue arrière droite – circuit
P0001|Régulateur de volume de carburant – circuit ouvert
P0002|Régulateur de volume de carburant – plage/performance du circuit
P0003|Régulateur de volume de carburant – circuit bas
P0004|Régulateur de volume de carburant – circuit haut
P0005|Électrovanne de coupure de carburant – circuit ouvert
P0006|Électrovanne de coupure de carburant – circuit bas
P0007|Électrovanne de coupure de carburant – circuit haut
P0008|Position moteur – performance du système (banc 1)
P0009|Position moteur – performance du système (banc 2)
P0010|Actionneur de déphaseur d'arbre à cames A (admission) banc 1 – circuit
P0011|Calage de l'arbre à cames A (admission) banc 1 – trop avancé ou performance du système
P0012|Calage de l'arbre à cames A (admission) banc 1 – trop retardé
P0013|Actionneur de déphaseur d'arbre à cames B (échappement) banc 1 – circuit
P0014|Calage de l'arbre à cames B (échappement) banc 1 – trop avancé ou performance du système
P0015|Calage de l'arbre à cames B (échappement) banc 1 – trop retardé
P0016|Corrélation position vilebrequin / arbre à cames (banc 1, capteur A)
P0017|Corrélation position vilebrequin / arbre à cames (banc 1, capteur B)
P0018|Corrélation position vilebrequin / arbre à cames (banc 2, capteur A)
P0019|Corrélation position vilebrequin / arbre à cames (banc 2, capteur B)
P0020|Actionneur de déphaseur d'arbre à cames A banc 2 – circuit
P0021|Calage de l'arbre à cames A banc 2 – trop avancé ou performance du système
P0022|Calage de l'arbre à cames A banc 2 – trop retardé
P0023|Actionneur de déphaseur d'arbre à cames B banc 2 – circuit
P0024|Calage de l'arbre à cames B banc 2 – trop avancé ou performance du système
P0025|Calage de l'arbre à cames B banc 2 – trop retardé
P0026|Électrovanne de commande des soupapes d'admission (banc 1) – plage/performance
P0027|Électrovanne de commande des soupapes d'échappement (banc 1) – plage/performance
P0028|Électrovanne de commande des soupapes d'admission (banc 2) – plage/performance
P0029|Électrovanne de commande des soupapes d'échappement (banc 2) – plage/performance
P0030|Chauffage sonde O2 banc 1 sonde 1 – circuit de commande
P0031|Chauffage sonde O2 banc 1 sonde 1 – circuit de commande bas
P0032|Chauffage sonde O2 banc 1 sonde 1 – circuit de commande haut
P0033|Électrovanne de décharge du turbo – circuit de commande
P0034|Électrovanne de décharge du turbo – circuit de commande bas
P0035|Électrovanne de décharge du turbo – circuit de commande haut
P0036|Chauffage sonde O2 banc 1 sonde 2 – circuit de commande
P0037|Chauffage sonde O2 banc 1 sonde 2 – circuit de commande bas
P0038|Chauffage sonde O2 banc 1 sonde 2 – circuit de commande haut
P0039|Électrovanne de décharge du turbo – plage/performance
P0040|Signaux des sondes O2 inversés (banc 1 / banc 2, sonde 1)
P0041|Signaux des sondes O2 inversés (banc 1 / banc 2, sonde 2)
P0042|Chauffage sonde O2 banc 1 sonde 3 – circuit de commande
P0043|Chauffage sonde O2 banc 1 sonde 3 – circuit de commande bas
P0044|Chauffage sonde O2 banc 1 sonde 3 – circuit de commande haut
P0045|Électrovanne de régulation de suralimentation A – circuit de commande ouvert
P0046|Électrovanne de régulation de suralimentation A – plage/performance
P0047|Électrovanne de régulation de suralimentation A – circuit bas
P0048|Électrovanne de régulation de suralimentation A – circuit haut
P0049|Turbocompresseur – survitesse de la turbine
P0050|Chauffage sonde O2 banc 2 sonde 1 – circuit de commande
P0051|Chauffage sonde O2 banc 2 sonde 1 – circuit de commande bas
P0052|Chauffage sonde O2 banc 2 sonde 1 – circuit de commande haut
P0053|Chauffage sonde O2 banc 1 sonde 1 – résistance
P0054|Chauffage sonde O2 banc 1 sonde 2 – résistance
P0055|Chauffage sonde O2 banc 1 sonde 3 – résistance
P0056|Chauffage sonde O2 banc 2 sonde 2 – circuit de commande
P0057|Chauffage sonde O2 banc 2 sonde 2 – circuit de commande bas
P0058|Chauffage sonde O2 banc 2 sonde 2 – circuit de commande haut
P0059|Chauffage sonde O2 banc 2 sonde 1 – résistance
P0060|Chauffage sonde O2 banc 2 sonde 2 – résistance
P0061|Chauffage sonde O2 banc 2 sonde 3 – résistance
P0062|Chauffage sonde O2 banc 2 sonde 3 – circuit de commande
P0063|Chauffage sonde O2 banc 2 sonde 3 – circuit de commande bas
P0064|Chauffage sonde O2 banc 2 sonde 3 – circuit de commande haut
P0065|Injecteur assisté par air – plage/performance
P0066|Injecteur assisté par air – circuit de commande
P0067|Injecteur assisté par air – circuit haut
P0068|Corrélation capteur MAP/MAF et position du papillon
P0069|Corrélation pression collecteur / pression atmosphérique
P0070|Capteur de température d'air extérieur – circuit défaillant
P0071|Capteur de température d'air extérieur – plage/performance
P0072|Capteur de température d'air extérieur – signal bas
P0073|Capteur de température d'air extérieur – signal haut
P0074|Capteur de température d'air extérieur – circuit intermittent
P0075|Électrovanne de soupapes d'admission (banc 1) – circuit de commande
P0076|Électrovanne de soupapes d'admission (banc 1) – circuit de commande bas
P0077|Électrovanne de soupapes d'admission (banc 1) – circuit de commande haut
P0078|Électrovanne de soupapes d'échappement (banc 1) – circuit de commande
P0079|Électrovanne de soupapes d'échappement (banc 1) – circuit de commande bas
P007A|Électrovanne de soupapes d'échappement (banc 1) – circuit de commande haut
P0081|Électrovanne de soupapes d'admission (banc 2) – circuit de commande
P0082|Électrovanne de soupapes d'admission (banc 2) – circuit de commande bas
P0083|Électrovanne de soupapes d'admission (banc 2) – circuit de commande haut
P0084|Électrovanne de soupapes d'échappement (banc 2) – circuit de commande
P0085|Électrovanne de soupapes d'échappement (banc 2) – circuit de commande bas
P0086|Électrovanne de soupapes d'échappement (banc 2) – circuit de commande haut
P0087|Pression de rampe / du système d'alimentation trop basse
P0088|Pression de rampe / du système d'alimentation trop haute
P0089|Régulateur de pression de carburant 1 – performance
P0090|Régulateur de pression de carburant 1 – circuit de commande
P0091|Régulateur de pression de carburant 1 – circuit de commande bas
P0092|Régulateur de pression de carburant 1 – circuit de commande haut
P0093|Fuite importante détectée dans le circuit de carburant
P0094|Petite fuite détectée dans le circuit de carburant
P0095|Capteur de température d'air d'admission 2 – circuit défaillant
P0096|Capteur de température d'air d'admission 2 – plage/performance
P0097|Capteur de température d'air d'admission 2 – signal bas
P0098|Capteur de température d'air d'admission 2 – signal haut
P0099|Capteur de température d'air d'admission 2 – circuit intermittent
P0100|Débitmètre d'air (MAF) – circuit défaillant
P0101|Débitmètre d'air (MAF) – plage/performance
P0102|Débitmètre d'air (MAF) – signal bas
P0103|Débitmètre d'air (MAF) – signal haut
P0104|Débitmètre d'air (MAF) – circuit intermittent
P0105|Capteur de pression collecteur (MAP) / pression atmosphérique – circuit défaillant
P0106|Capteur de pression collecteur (MAP) / pression atmosphérique – plage/performance
P0107|Capteur de pression collecteur (MAP) / pression atmosphérique – signal bas
P0108|Capteur de pression collecteur (MAP) / pression atmosphérique – signal haut
P0109|Capteur de pression collecteur (MAP) / pression atmosphérique – circuit intermittent
P0110|Capteur de température d'air d'admission – circuit défaillant
P0111|Capteur de température d'air d'admission – plage/performance
P0112|Capteur de température d'air d'admission – signal bas
P0113|Capteur de température d'air d'admission – signal haut
P0114|Capteur de température d'air d'admission – circuit intermittent
P0115|Capteur de température du liquide de refroidissement – circuit défaillant
P0116|Capteur de température du liquide de refroidissement – plage/performance
P0117|Capteur de température du liquide de refroidissement – signal bas
P0118|Capteur de température du liquide de refroidissement – signal haut
P0119|Capteur de température du liquide de refroidissement – circuit intermittent
P0120|Capteur de position papillon / pédale A – circuit défaillant
P0121|Capteur de position papillon / pédale A – plage/performance
P0122|Capteur de position papillon / pédale A – signal bas
P0123|Capteur de position papillon / pédale A – signal haut
P0124|Capteur de position papillon / pédale A – circuit intermittent
P0125|Température du liquide insuffisante pour la régulation en boucle fermée
P0126|Température du liquide insuffisante pour un fonctionnement stable
P0127|Température d'air d'admission trop élevée
P0128|Thermostat – liquide sous la température de régulation (thermostat ouvert ?)
P0129|Pression atmosphérique trop basse
P0148|Erreur de distribution du carburant
P0149|Erreur de calage de l'injection
P0168|Température du carburant trop élevée
P0169|Composition du carburant incorrecte
P0170|Correction de carburant (banc 1) – défaillance
P0171|Mélange trop pauvre (banc 1)
P0172|Mélange trop riche (banc 1)
P0173|Correction de carburant (banc 2) – défaillance
P0174|Mélange trop pauvre (banc 2)
P0175|Mélange trop riche (banc 2)
P0176|Capteur de composition du carburant – circuit défaillant
P0177|Capteur de composition du carburant – plage/performance
P0178|Capteur de composition du carburant – signal bas
P0179|Capteur de composition du carburant – signal haut
P0180|Capteur de température du carburant A – circuit défaillant
P0181|Capteur de température du carburant A – plage/performance
P0182|Capteur de température du carburant A – signal bas
P0183|Capteur de température du carburant A – signal haut
P0184|Capteur de température du carburant A – circuit intermittent
P0185|Capteur de température du carburant B – circuit défaillant
P0186|Capteur de température du carburant B – plage/performance
P0187|Capteur de température du carburant B – signal bas
P0188|Capteur de température du carburant B – signal haut
P0189|Capteur de température du carburant B – circuit intermittent
P0190|Capteur de pression de rampe carburant – circuit défaillant
P0191|Capteur de pression de rampe carburant – plage/performance
P0192|Capteur de pression de rampe carburant – signal bas
P0193|Capteur de pression de rampe carburant – signal haut
P0194|Capteur de pression de rampe carburant – circuit intermittent
P0195|Capteur de température d'huile moteur – circuit défaillant
P0196|Capteur de température d'huile moteur – plage/performance
P0197|Capteur de température d'huile moteur – signal bas
P0198|Capteur de température d'huile moteur – signal haut
P0199|Capteur de température d'huile moteur – circuit intermittent
P0200|Injecteurs – circuit défaillant
P0213|Injecteur de démarrage à froid 1 – circuit
P0214|Injecteur de démarrage à froid 2 – circuit
P0215|Électrovanne d'arrêt moteur – circuit
P0216|Commande d'avance à l'injection – circuit
P0217|Surchauffe du moteur (température excessive)
P0218|Surchauffe de l'huile de boîte de vitesses
P0219|Survitesse du moteur
P0220|Capteur de position papillon / pédale B – circuit défaillant
P0221|Capteur de position papillon / pédale B – plage/performance
P0222|Capteur de position papillon / pédale B – signal bas
P0223|Capteur de position papillon / pédale B – signal haut
P0224|Capteur de position papillon / pédale B – circuit intermittent
P0225|Capteur de position papillon / pédale C – circuit défaillant
P0226|Capteur de position papillon / pédale C – plage/performance
P0227|Capteur de position papillon / pédale C – signal bas
P0228|Capteur de position papillon / pédale C – signal haut
P0229|Capteur de position papillon / pédale C – circuit intermittent
P0230|Pompe à carburant – circuit primaire
P0231|Pompe à carburant – circuit secondaire bas
P0232|Pompe à carburant – circuit secondaire haut
P0233|Pompe à carburant – circuit secondaire intermittent
P0234|Surpression de suralimentation (turbo – overboost)
P0235|Capteur de pression de suralimentation A – circuit défaillant
P0236|Capteur de pression de suralimentation A – plage/performance
P0237|Capteur de pression de suralimentation A – signal bas
P0238|Capteur de pression de suralimentation A – signal haut
P0239|Capteur de pression de suralimentation B – circuit défaillant
P023A|Capteur de pression de suralimentation B – plage/performance
P023B|Capteur de pression de suralimentation B – signal bas
P023C|Capteur de pression de suralimentation B – signal haut
P0243|Électrovanne de wastegate A – circuit défaillant
P0244|Électrovanne de wastegate A – plage/performance
P0245|Électrovanne de wastegate A – circuit bas
P0246|Électrovanne de wastegate A – circuit haut
P0247|Électrovanne de wastegate B – circuit défaillant
P0248|Électrovanne de wastegate B – plage/performance
P0249|Électrovanne de wastegate B – circuit bas
P024A|Électrovanne de wastegate B – circuit haut
P0251|Pompe d'injection – commande de dosage A – circuit défaillant
P0252|Pompe d'injection – commande de dosage A – plage/performance
P0253|Pompe d'injection – commande de dosage A – signal bas
P0254|Pompe d'injection – commande de dosage A – signal haut
P0255|Pompe d'injection – commande de dosage A – circuit intermittent
P0256|Pompe d'injection – commande de dosage B – circuit défaillant
P0257|Pompe d'injection – commande de dosage B – plage/performance
P0258|Pompe d'injection – commande de dosage B – signal bas
P0259|Pompe d'injection – commande de dosage B – signal haut
P025A|Pompe d'injection – commande de dosage B – circuit intermittent
P0297|Survitesse du véhicule
P0298|Surchauffe de l'huile moteur
P0299|Pression de suralimentation insuffisante (turbo – underboost)
P0300|Ratés d'allumage aléatoires / sur plusieurs cylindres
P0313|Ratés d'allumage détectés avec un niveau de carburant bas
P0314|Ratés d'allumage sur un cylindre (non identifié)
P0315|Variation du système de position vilebrequin non apprise
P0316|Ratés d'allumage détectés au démarrage (1000 premiers tours)
P0320|Capteur de régime / signal d'allumage – circuit d'entrée – défaillance
P0321|Capteur de régime / signal d'allumage – circuit d'entrée – plage/performance
P0322|Capteur de régime / signal d'allumage – circuit d'entrée – aucun signal
P0323|Capteur de régime / signal d'allumage – circuit d'entrée – intermittent
P0324|Système de contrôle du cliquetis – erreur
P0325|Capteur de cliquetis 1 (banc 1) – circuit défaillant
P0326|Capteur de cliquetis 1 (banc 1) – plage/performance
P0327|Capteur de cliquetis 1 (banc 1) – signal bas
P0328|Capteur de cliquetis 1 (banc 1) – signal haut
P0329|Capteur de cliquetis 1 (banc 1) – circuit intermittent
P0330|Capteur de cliquetis 2 (banc 2) – circuit défaillant
P0331|Capteur de cliquetis 2 (banc 2) – plage/performance
P0332|Capteur de cliquetis 2 (banc 2) – signal bas
P0333|Capteur de cliquetis 2 (banc 2) – signal haut
P0334|Capteur de cliquetis 2 (banc 2) – circuit intermittent
P0335|Capteur de position vilebrequin A (PMH / régime) – circuit défaillant
P0336|Capteur de position vilebrequin A (PMH / régime) – plage/performance
P0337|Capteur de position vilebrequin A (PMH / régime) – signal bas
P0338|Capteur de position vilebrequin A (PMH / régime) – signal haut
P0339|Capteur de position vilebrequin A (PMH / régime) – circuit intermittent
P0340|Capteur de position d'arbre à cames A (banc 1) – circuit défaillant
P0341|Capteur de position d'arbre à cames A (banc 1) – plage/performance
P0342|Capteur de position d'arbre à cames A (banc 1) – signal bas
P0343|Capteur de position d'arbre à cames A (banc 1) – signal haut
P0344|Capteur de position d'arbre à cames A (banc 1) – circuit intermittent
P0345|Capteur de position d'arbre à cames A (banc 2) – circuit défaillant
P0346|Capteur de position d'arbre à cames A (banc 2) – plage/performance
P0347|Capteur de position d'arbre à cames A (banc 2) – signal bas
P0348|Capteur de position d'arbre à cames A (banc 2) – signal haut
P0349|Capteur de position d'arbre à cames A (banc 2) – circuit intermittent
P0350|Bobines d'allumage – circuit primaire/secondaire
P0365|Capteur de position d'arbre à cames B (banc 1) – circuit défaillant
P0366|Capteur de position d'arbre à cames B (banc 1) – plage/performance
P0367|Capteur de position d'arbre à cames B (banc 1) – signal bas
P0368|Capteur de position d'arbre à cames B (banc 1) – signal haut
P0369|Capteur de position d'arbre à cames B (banc 1) – circuit intermittent
P0370|Signal de référence haute résolution A – défaillance
P0371|Signal de référence haute résolution A – trop d'impulsions
P0372|Signal de référence haute résolution A – trop peu d'impulsions
P0373|Signal de référence haute résolution A – impulsions intermittentes
P0374|Signal de référence haute résolution A – aucune impulsion
P0375|Signal de référence haute résolution B – défaillance
P0376|Signal de référence haute résolution B – trop d'impulsions
P0377|Signal de référence haute résolution B – trop peu d'impulsions
P0378|Signal de référence haute résolution B – impulsions intermittentes
P0379|Signal de référence haute résolution B – aucune impulsion
P0380|Bougies de préchauffage – circuit A
P0381|Témoin de préchauffage – circuit
P0382|Bougies de préchauffage – circuit B
P0383|Module de préchauffage – circuit de commande bas
P0384|Module de préchauffage – circuit de commande haut
P0385|Capteur de position vilebrequin B – circuit défaillant
P0386|Capteur de position vilebrequin B – plage/performance
P0387|Capteur de position vilebrequin B – signal bas
P0388|Capteur de position vilebrequin B – signal haut
P0389|Capteur de position vilebrequin B – circuit intermittent
P0390|Capteur de position d'arbre à cames B (banc 2) – circuit défaillant
P0391|Capteur de position d'arbre à cames B (banc 2) – plage/performance
P0392|Capteur de position d'arbre à cames B (banc 2) – signal bas
P0393|Capteur de position d'arbre à cames B (banc 2) – signal haut
P0394|Capteur de position d'arbre à cames B (banc 2) – circuit intermittent
P0400|Recirculation des gaz d'échappement (EGR) – débit défaillant
P0401|EGR – débit insuffisant
P0402|EGR – débit excessif
P0403|EGR – circuit de commande
P0404|EGR – plage/performance du circuit
P0405|Capteur de position EGR A – signal bas
P0406|Capteur de position EGR A – signal haut
P0407|Capteur de position EGR B – signal bas
P0408|Capteur de position EGR B – signal haut
P0409|Capteur EGR A – circuit
P0410|Injection d'air secondaire – défaillance
P0411|Injection d'air secondaire – débit incorrect
P0412|Électrovanne d'air secondaire A – circuit défaillant
P0413|Électrovanne d'air secondaire A – circuit ouvert
P0414|Électrovanne d'air secondaire A – court-circuit
P0415|Électrovanne d'air secondaire B – circuit défaillant
P0416|Électrovanne d'air secondaire B – circuit ouvert
P0417|Électrovanne d'air secondaire B – court-circuit
P0418|Relais de pompe à air secondaire A – circuit
P0419|Relais de pompe à air secondaire B – circuit
P0420|Efficacité du catalyseur sous le seuil (banc 1)
P0421|Efficacité du catalyseur de préchauffage sous le seuil (banc 1)
P0422|Efficacité du catalyseur principal sous le seuil (banc 1)
P0423|Efficacité du catalyseur chauffé sous le seuil (banc 1)
P0424|Température du catalyseur chauffé sous le seuil (banc 1)
P0425|Capteur de température du catalyseur (banc 1) – circuit défaillant
P0426|Capteur de température du catalyseur (banc 1) – plage/performance
P0427|Capteur de température du catalyseur (banc 1) – signal bas
P0428|Capteur de température du catalyseur (banc 1) – signal haut
P0429|Chauffage du catalyseur (banc 1) – circuit de commande
P0430|Efficacité du catalyseur sous le seuil (banc 2)
P0431|Efficacité du catalyseur de préchauffage sous le seuil (banc 2)
P0432|Efficacité du catalyseur principal sous le seuil (banc 2)
P0433|Efficacité du catalyseur chauffé sous le seuil (banc 2)
P0434|Température du catalyseur chauffé sous le seuil (banc 2)
P0435|Capteur de température du catalyseur (banc 2) – circuit défaillant
P0436|Capteur de température du catalyseur (banc 2) – plage/performance
P0437|Capteur de température du catalyseur (banc 2) – signal bas
P0438|Capteur de température du catalyseur (banc 2) – signal haut
P0439|Chauffage du catalyseur (banc 2) – circuit de commande
P0440|Recyclage des vapeurs d'essence (EVAP) – défaillance
P0441|EVAP – débit de purge incorrect
P0442|EVAP – petite fuite détectée
P0443|Électrovanne de purge canister – circuit
P0444|Électrovanne de purge canister – circuit ouvert
P0445|Électrovanne de purge canister – court-circuit
P0446|EVAP – commande de mise à l'air – circuit
P0447|EVAP – commande de mise à l'air – circuit ouvert
P0448|EVAP – commande de mise à l'air – court-circuit
P0449|EVAP – électrovanne de mise à l'air – circuit
P0450|Capteur de pression EVAP – circuit défaillant
P0451|Capteur de pression EVAP – plage/performance
P0452|Capteur de pression EVAP – signal bas
P0453|Capteur de pression EVAP – signal haut
P0454|Capteur de pression EVAP – circuit intermittent
P0455|EVAP – fuite importante détectée
P0456|EVAP – très petite fuite détectée
P0457|EVAP – fuite détectée (bouchon de réservoir desserré ou absent)
P0458|Électrovanne de purge canister – circuit bas
P0459|Électrovanne de purge canister – circuit haut
P0460|Capteur de niveau de carburant – circuit défaillant
P0461|Capteur de niveau de carburant – plage/performance
P0462|Capteur de niveau de carburant – signal bas
P0463|Capteur de niveau de carburant – signal haut
P0464|Capteur de niveau de carburant – circuit intermittent
P0465|Capteur de débit de purge EVAP – circuit défaillant
P0466|Capteur de débit de purge EVAP – plage/performance
P0467|Capteur de débit de purge EVAP – signal bas
P0468|Capteur de débit de purge EVAP – signal haut
P0469|Capteur de débit de purge EVAP – circuit intermittent
P0470|Capteur de pression d'échappement – circuit défaillant
P0471|Capteur de pression d'échappement – plage/performance
P0472|Capteur de pression d'échappement – signal bas
P0473|Capteur de pression d'échappement – signal haut
P0474|Capteur de pression d'échappement – circuit intermittent
P0475|Vanne de régulation de pression d'échappement – circuit défaillant
P0476|Vanne de régulation de pression d'échappement – plage/performance
P0477|Vanne de régulation de pression d'échappement – signal bas
P0478|Vanne de régulation de pression d'échappement – signal haut
P0479|Vanne de régulation de pression d'échappement – circuit intermittent
P0480|Motoventilateur de refroidissement 1 – circuit de commande
P0481|Motoventilateur de refroidissement 2 – circuit de commande
P0482|Motoventilateur de refroidissement 3 – circuit de commande
P0483|Motoventilateur de refroidissement – contrôle de cohérence
P0484|Motoventilateur de refroidissement – surintensité
P0485|Motoventilateur de refroidissement – circuit d'alimentation/masse
P0486|Capteur de position EGR B – circuit
P0487|Commande du papillon EGR – circuit
P0488|Commande du papillon EGR – plage/performance
P0489|EGR – circuit de commande bas
P0490|EGR – circuit de commande haut
P0491|Injection d'air secondaire (banc 1) – défaillance
P0492|Injection d'air secondaire (banc 2) – défaillance
P0500|Capteur de vitesse du véhicule – défaillance
P0501|Capteur de vitesse du véhicule – plage/performance
P0502|Capteur de vitesse du véhicule – signal bas
P0503|Capteur de vitesse du véhicule – signal intermittent / erratique / haut
P0504|Corrélation contacteurs de frein A / B
P0505|Régulation du ralenti – défaillance
P0506|Régime de ralenti inférieur à la consigne
P0507|Régime de ralenti supérieur à la consigne
P0508|Régulation du ralenti – circuit bas
P0509|Régulation du ralenti – circuit haut
P0510|Contacteur de papillon fermé (pied levé) – défaillance
P0511|Régulation du ralenti – circuit
P0512|Commande de demande de démarreur – circuit
P0513|Clé d'antidémarrage non valide
P0515|Capteur de température de la batterie – circuit défaillant
P0516|Capteur de température de la batterie – plage/performance
P0517|Capteur de température de la batterie – signal bas
P0518|Capteur de température de la batterie – signal haut
P0520|Capteur / contacteur de pression d'huile moteur – circuit défaillant
P0521|Capteur / contacteur de pression d'huile moteur – plage/performance
P0522|Capteur / contacteur de pression d'huile moteur – signal bas
P0523|Capteur / contacteur de pression d'huile moteur – signal haut
P0524|Pression d'huile moteur trop basse
P0530|Capteur de pression du fluide frigorigène (climatisation) – circuit défaillant
P0531|Capteur de pression du fluide frigorigène (climatisation) – plage/performance
P0532|Capteur de pression du fluide frigorigène (climatisation) – signal bas
P0533|Capteur de pression du fluide frigorigène (climatisation) – signal haut
P0534|Perte de charge en fluide frigorigène (climatisation)
P0535|Capteur de température de l'évaporateur (climatisation) – circuit
P0540|Réchauffeur d'air d'admission – circuit
P0550|Capteur de pression de direction assistée – circuit défaillant
P0551|Capteur de pression de direction assistée – plage/performance
P0552|Capteur de pression de direction assistée – signal bas
P0553|Capteur de pression de direction assistée – signal haut
P0554|Capteur de pression de direction assistée – circuit intermittent
P0555|Capteur de pression du servofrein – circuit
P0560|Tension du système (batterie) – défaillance
P0561|Tension du système instable
P0562|Tension du système trop basse
P0563|Tension du système trop haute
P0564|Commande multifonction du régulateur de vitesse – circuit
P0565|Régulateur de vitesse – signal marche
P0566|Régulateur de vitesse – signal arrêt
P0567|Régulateur de vitesse – signal reprise
P0568|Régulateur de vitesse – signal réglage
P0569|Régulateur de vitesse – signal décélération
P0570|Régulateur de vitesse – signal accélération
P0571|Contacteur de frein A (régulateur de vitesse) – circuit
P0572|Contacteur de frein A – circuit bas
P0573|Contacteur de frein A – circuit haut
P0574|Régulateur de vitesse – vitesse du véhicule trop élevée
P0575|Régulateur de vitesse – circuit d'entrée
P0579|Commande multifonction du régulateur – plage/performance
P0580|Commande multifonction du régulateur – circuit bas
P0581|Commande multifonction du régulateur – circuit haut
P0600|Liaison de communication série du calculateur – défaillance
P0601|Calculateur – erreur de somme de contrôle de la mémoire
P0602|Calculateur – erreur de programmation
P0603|Calculateur – erreur de mémoire permanente (KAM)
P0604|Calculateur – erreur de mémoire vive (RAM)
P0605|Calculateur – erreur de mémoire morte (ROM)
P0606|Calculateur – défaut du processeur
P0607|Calculateur – performance
P0608|Calculateur – sortie A du signal de vitesse
P0609|Calculateur – sortie B du signal de vitesse
P0610|Calculateur – erreur des options véhicule
P0611|Module de commande des injecteurs – performance
P0612|Relais du module de commande des injecteurs – circuit
P0613|Calculateur de boîte de vitesses – processeur
P0614|Incompatibilité calculateur moteur / calculateur de boîte
P0615|Relais du démarreur – circuit défaillant
P0616|Relais du démarreur – circuit bas
P0617|Relais du démarreur – circuit haut
P0620|Alternateur – circuit de commande
P0621|Témoin de charge (L) – circuit de commande
P0622|Excitation de l'alternateur (F) – circuit de commande
P0623|Témoin de l'alternateur – circuit de commande
P0624|Témoin du bouchon de réservoir – circuit de commande
P0625|Borne d'excitation de l'alternateur – circuit bas
P0626|Borne d'excitation de l'alternateur – circuit haut
P0627|Pompe à carburant – circuit de commande ouvert
P0628|Pompe à carburant – circuit de commande bas
P0629|Pompe à carburant – circuit de commande haut
P0630|VIN non programmé ou incompatible (calculateur moteur)
P0631|VIN non programmé ou incompatible (calculateur de boîte)
P0632|Kilométrage non programmé (calculateur moteur)
P0633|Code antidémarrage non programmé (calculateur moteur)
P0634|Température interne du calculateur trop élevée
P0635|Direction assistée – circuit de commande
P0636|Direction assistée – circuit bas
P0637|Direction assistée – circuit haut
P0638|Actionneur du papillon motorisé (banc 1) – plage/performance
P0639|Actionneur du papillon motorisé (banc 2) – plage/performance
P0640|Réchauffeur d'air d'admission – circuit de commande
P0641|Tension de référence des capteurs A – circuit ouvert
P0642|Tension de référence des capteurs A – circuit bas
P0643|Tension de référence des capteurs A – circuit haut
P0644|Affichage conducteur – communication série
P0645|Relais d'embrayage du compresseur de climatisation – circuit de commande
P0646|Relais d'embrayage du compresseur de climatisation – circuit de commande bas
P0647|Relais d'embrayage du compresseur de climatisation – circuit de commande haut
P0648|Témoin d'antidémarrage – circuit de commande
P0649|Témoin du régulateur de vitesse – circuit de commande
P0650|Témoin de défaut moteur (MIL) – circuit de commande
P0651|Tension de référence des capteurs B – circuit ouvert
P0652|Tension de référence des capteurs B – circuit bas
P0653|Tension de référence des capteurs B – circuit haut
P0654|Sortie du signal de régime moteur – circuit
P0655|Témoin de surchauffe moteur – circuit de commande
P0656|Sortie du niveau de carburant – circuit
P0657|Tension d'alimentation des actionneurs A – circuit ouvert
P0658|Tension d'alimentation des actionneurs A – circuit bas
P0659|Tension d'alimentation des actionneurs A – circuit haut
P0660|Électrovanne de collecteur d'admission (banc 1) – circuit de commande ouvert
P0661|Électrovanne de collecteur d'admission (banc 1) – circuit de commande bas
P0662|Électrovanne de collecteur d'admission (banc 1) – circuit de commande haut
P0663|Électrovanne de collecteur d'admission (banc 2) – circuit de commande ouvert
P0664|Électrovanne de collecteur d'admission (banc 2) – circuit de commande bas
P0665|Électrovanne de collecteur d'admission (banc 2) – circuit de commande haut
P0666|Capteur de température interne du calculateur – circuit défaillant
P0667|Capteur de température interne du calculateur – plage/performance
P0668|Capteur de température interne du calculateur – signal bas
P0669|Capteur de température interne du calculateur – signal haut
P0670|Module de préchauffage – circuit
P0683|Module de préchauffage – communication avec le calculateur moteur
P0684|Module de préchauffage – plage/performance de la communication
P0685|Relais principal du calculateur – circuit de commande ouvert
P0686|Relais principal du calculateur – circuit de commande bas
P0687|Relais principal du calculateur – circuit de commande haut
P0688|Relais principal du calculateur – détection – circuit ouvert
P0689|Relais principal du calculateur – détection – circuit bas
P068A|Relais principal du calculateur – détection – circuit haut
P0691|Motoventilateur 1 – circuit de commande bas
P0692|Motoventilateur 1 – circuit de commande haut
P0693|Motoventilateur 2 – circuit de commande bas
P0694|Motoventilateur 2 – circuit de commande haut
P0695|Motoventilateur 3 – circuit de commande bas
P0696|Motoventilateur 3 – circuit de commande haut
P0697|Tension de référence des capteurs C – circuit ouvert
P0698|Tension de référence des capteurs C – circuit bas
P0699|Tension de référence des capteurs C – circuit haut
P0700|Système de commande de la boîte de vitesses – défaut (lire le calculateur de boîte)
P0701|Système de commande de la boîte de vitesses – plage/performance
P0702|Système de commande de la boîte de vitesses – défaut électrique
P0703|Contacteur de frein B – circuit
P0704|Contacteur d'embrayage – circuit d'entrée
P0705|Capteur de position du levier de vitesses (PRNDL) – circuit défaillant
P0706|Capteur de position du levier de vitesses (PRNDL) – plage/performance
P0707|Capteur de position du levier de vitesses (PRNDL) – signal bas
P0708|Capteur de position du levier de vitesses (PRNDL) – signal haut
P0709|Capteur de position du levier de vitesses (PRNDL) – circuit intermittent
P0710|Capteur de température d'huile de boîte – circuit défaillant
P0711|Capteur de température d'huile de boîte – plage/performance
P0712|Capteur de température d'huile de boîte – signal bas
P0713|Capteur de température d'huile de boîte – signal haut
P0714|Capteur de température d'huile de boîte – circuit intermittent
P0715|Capteur de vitesse d'entrée / turbine de boîte – circuit défaillant
P0716|Capteur de vitesse d'entrée / turbine de boîte – plage/performance
P0717|Capteur de vitesse d'entrée / turbine de boîte – aucun signal
P0718|Capteur de vitesse d'entrée / turbine de boîte – circuit intermittent
P0719|Contacteur de frein B – circuit bas
P0720|Capteur de vitesse de sortie de boîte – circuit défaillant
P0721|Capteur de vitesse de sortie de boîte – plage/performance
P0722|Capteur de vitesse de sortie de boîte – aucun signal
P0723|Capteur de vitesse de sortie de boîte – circuit intermittent
P0724|Contacteur de frein B – circuit haut
P0725|Entrée régime moteur (boîte) – circuit défaillant
P0726|Entrée régime moteur (boîte) – plage/performance
P0727|Entrée régime moteur (boîte) – aucun signal
P0728|Entrée régime moteur (boîte) – circuit intermittent
P0730|Rapport de démultiplication incorrect
P0731|Rapport incorrect – 1re
P0732|Rapport incorrect – 2e
P0733|Rapport incorrect – 3e
P0734|Rapport incorrect – 4e
P0735|Rapport incorrect – 5e
P0736|Rapport incorrect – marche arrière
P0740|Embrayage de convertisseur de couple – circuit défaillant
P0741|Embrayage de convertisseur de couple – performance ou bloqué ouvert
P0742|Embrayage de convertisseur de couple – bloqué fermé
P0743|Embrayage de convertisseur de couple – défaut électrique
P0744|Embrayage de convertisseur de couple – circuit intermittent
P0745|Électrovanne de pression A (boîte) – circuit défaillant
P0746|Électrovanne de pression A (boîte) – performance ou bloquée ouverte
P0747|Électrovanne de pression A (boîte) – bloquée fermée
P0748|Électrovanne de pression A (boîte) – défaut électrique
P0749|Électrovanne de pression A (boîte) – circuit intermittent
P0750|Électrovanne de passage A – circuit défaillant
P0751|Électrovanne de passage A – performance ou bloquée ouverte
P0752|Électrovanne de passage A – bloquée fermée
P0753|Électrovanne de passage A – défaut électrique
P0754|Électrovanne de passage A – circuit intermittent
P0755|Électrovanne de passage B – circuit défaillant
P0756|Électrovanne de passage B – performance ou bloquée ouverte
P0757|Électrovanne de passage B – bloquée fermée
P0758|Électrovanne de passage B – défaut électrique
P0759|Électrovanne de passage B – circuit intermittent
P0760|Électrovanne de passage C – circuit défaillant
P0761|Électrovanne de passage C – performance ou bloquée ouverte
P0762|Électrovanne de passage C – bloquée fermée
P0763|Électrovanne de passage C – défaut électrique
P0764|Électrovanne de passage C – circuit intermittent
P0765|Électrovanne de passage D – circuit défaillant
P0766|Électrovanne de passage D – performance ou bloquée ouverte
P0767|Électrovanne de passage D – bloquée fermée
P0768|Électrovanne de passage D – défaut électrique
P0769|Électrovanne de passage D – circuit intermittent
P0770|Électrovanne de passage E – circuit défaillant
P0771|Électrovanne de passage E – performance ou bloquée ouverte
P0772|Électrovanne de passage E – bloquée fermée
P0773|Électrovanne de passage E – défaut électrique
P0774|Électrovanne de passage E – circuit intermittent
P0780|Passage de rapport – défaillance
P0781|Passage 1-2 – défaillance
P0782|Passage 2-3 – défaillance
P0783|Passage 3-4 – défaillance
P0784|Passage 4-5 – défaillance
P0785|Électrovanne de temporisation de passage – circuit défaillant
P0786|Électrovanne de temporisation de passage – plage/performance
P0787|Électrovanne de temporisation de passage – signal bas
P0788|Électrovanne de temporisation de passage – signal haut
P0789|Électrovanne de temporisation de passage – circuit intermittent
P0790|Contacteur de mode (normal / sport) – circuit
P0791|Capteur de vitesse d'arbre intermédiaire – circuit défaillant
P0792|Capteur de vitesse d'arbre intermédiaire – plage/performance
P0793|Capteur de vitesse d'arbre intermédiaire – aucun signal
P0794|Capteur de vitesse d'arbre intermédiaire – circuit intermittent
P0795|Électrovanne de pression C (boîte) – circuit défaillant
P0796|Électrovanne de pression C (boîte) – performance ou bloquée ouverte
P0797|Électrovanne de pression C (boîte) – bloquée fermée
P0798|Électrovanne de pression C (boîte) – défaut électrique
P0799|Électrovanne de pression C (boîte) – circuit intermittent
P0800|Commande de boîte de transfert – demande d'allumage du MIL
P0801|Inhibition de la marche arrière – circuit de commande
P0805|Capteur de position d'embrayage – circuit défaillant
P0806|Capteur de position d'embrayage – plage/performance
P0807|Capteur de position d'embrayage – signal bas
P0808|Capteur de position d'embrayage – signal haut
P0809|Capteur de position d'embrayage – circuit intermittent
P0810|Erreur de commande de position d'embrayage
P0815|Contacteur de rétrogradation – circuit
P0816|Contacteur de passage supérieur – circuit
P0820|Capteur de position X-Y du levier de vitesses – circuit
P0830|Contacteur de pédale d'embrayage A – circuit défaillant
P0831|Contacteur de pédale d'embrayage A – circuit bas
P0832|Contacteur de pédale d'embrayage A – circuit haut
P0833|Contacteur de pédale d'embrayage B – circuit défaillant
P0834|Contacteur de pédale d'embrayage B – circuit bas
P0835|Contacteur de pédale d'embrayage B – circuit haut
P0840|Capteur / contacteur de pression de fluide de boîte A – circuit défaillant
P0841|Capteur / contacteur de pression de fluide de boîte A – plage/performance
P0842|Capteur / contacteur de pression de fluide de boîte A – signal bas
P0843|Capteur / contacteur de pression de fluide de boîte A – signal haut
P0844|Capteur / contacteur de pression de fluide de boîte A – circuit intermittent
P0845|Capteur / contacteur de pression de fluide de boîte B – circuit défaillant
P0846|Capteur / contacteur de pression de fluide de boîte B – plage/performance
P0847|Capteur / contacteur de pression de fluide de boîte B – signal bas
P0848|Capteur / contacteur de pression de fluide de boîte B – signal haut
P0849|Capteur / contacteur de pression de fluide de boîte B – circuit intermittent
P0850|Contacteur point mort / stationnement – circuit d'entrée
P0868|Pression de fluide de boîte basse
P0869|Pression de fluide de boîte haute
P0900|Actionneur d'embrayage – circuit ouvert
P0901|Actionneur d'embrayage – plage/performance
P0902|Actionneur d'embrayage – circuit bas
P0903|Actionneur d'embrayage – circuit haut
P2000|Efficacité du piège à NOx sous le seuil (banc 1)
P2002|Efficacité du filtre à particules sous le seuil (banc 1)
P2004|Volets de collecteur d'admission (banc 1) – bloqués ouverts
P2005|Volets de collecteur d'admission (banc 2) – bloqués ouverts
P2006|Volets de collecteur d'admission (banc 1) – bloqués fermés
P2007|Volets de collecteur d'admission (banc 2) – bloqués fermés
P2008|Commande des volets de collecteur d'admission (banc 1) – circuit de commande ouvert
P2009|Commande des volets de collecteur d'admission (banc 1) – circuit de commande bas
P200A|Commande des volets de collecteur d'admission (banc 1) – circuit de commande haut
P2014|Capteur de position des volets d'admission (banc 1) – circuit défaillant
P2015|Capteur de position des volets d'admission (banc 1) – plage/performance
P2016|Capteur de position des volets d'admission (banc 1) – signal bas
P2017|Capteur de position des volets d'admission (banc 1) – signal haut
P2018|Capteur de position des volets d'admission (banc 1) – circuit intermittent
P2100|Moteur de l'actionneur de papillon – circuit ouvert
P2101|Moteur de l'actionneur de papillon – plage/performance
P2102|Moteur de l'actionneur de papillon – circuit bas
P2103|Moteur de l'actionneur de papillon – circuit haut
P2104|Papillon motorisé – mode dégradé forcé (ralenti)
P2105|Papillon motorisé – arrêt moteur forcé
P2106|Papillon motorisé – puissance limitée forcée
P2107|Module de l'actionneur de papillon – processeur
P2108|Module de l'actionneur de papillon – performance
P2109|Capteur de position papillon / pédale A – butée basse
P2110|Papillon motorisé – régime limité forcé
P2111|Actionneur de papillon – bloqué ouvert
P2112|Actionneur de papillon – bloqué fermé
P2118|Moteur de l'actionneur de papillon – courant plage/performance
P2119|Boîtier papillon motorisé – plage/performance
P2120|Capteur de position pédale / papillon D – circuit défaillant
P2121|Capteur de position pédale / papillon D – plage/performance
P2122|Capteur de position pédale / papillon D – signal bas
P2123|Capteur de position pédale / papillon D – signal haut
P2124|Capteur de position pédale / papillon D – circuit intermittent
P2125|Capteur de position pédale / papillon E – circuit défaillant
P2126|Capteur de position pédale / papillon E – plage/performance
P2127|Capteur de position pédale / papillon E – signal bas
P2128|Capteur de position pédale / papillon E – signal haut
P2129|Capteur de position pédale / papillon E – circuit intermittent
P2130|Capteur de position pédale / papillon F – circuit défaillant
P2131|Capteur de position pédale / papillon F – plage/performance
P2132|Capteur de position pédale / papillon F – signal bas
P2133|Capteur de position pédale / papillon F – signal haut
P2134|Capteur de position pédale / papillon F – circuit intermittent
P2135|Corrélation des capteurs de position papillon / pédale A et B
P2136|Corrélation des capteurs de position papillon / pédale A et C
P2137|Corrélation des capteurs de position papillon / pédale B et C
P2138|Corrélation des capteurs de position pédale / papillon D et E
P2139|Corrélation des capteurs de position pédale / papillon D et F
P2140|Corrélation des capteurs de position pédale / papillon E et F
P2146|Alimentation des injecteurs groupe A – circuit ouvert
P2147|Alimentation des injecteurs groupe A – circuit bas
P2148|Alimentation des injecteurs groupe A – circuit haut
P2149|Alimentation des injecteurs groupe B – circuit ouvert
P214A|Alimentation des injecteurs groupe B – circuit bas
P214B|Alimentation des injecteurs groupe B – circuit haut
P2177|Mélange trop pauvre hors ralenti (banc 1)
P2178|Mélange trop riche hors ralenti (banc 1)
P2179|Mélange trop pauvre hors ralenti (banc 2)
P2180|Mélange trop riche hors ralenti (banc 2)
P2181|Performance du système de refroidissement
P2182|Capteur de température du liquide de refroidissement 2 – circuit défaillant
P2183|Capteur de température du liquide de refroidissement 2 – plage/performance
P2184|Capteur de température du liquide de refroidissement 2 – signal bas
P2185|Capteur de température du liquide de refroidissement 2 – signal haut
P2186|Capteur de température du liquide de refroidissement 2 – circuit intermittent
P2187|Mélange trop pauvre au ralenti (banc 1)
P2188|Mélange trop riche au ralenti (banc 1)
P2189|Mélange trop pauvre au ralenti (banc 2)
P2190|Mélange trop riche au ralenti (banc 2)
P2195|Sonde O2 banc 1 sonde 1 – signal bloqué pauvre
P2196|Sonde O2 banc 1 sonde 1 – signal bloqué riche
P2197|Sonde O2 banc 2 sonde 1 – signal bloqué pauvre
P2198|Sonde O2 banc 2 sonde 1 – signal bloqué riche
P2226|Capteur de pression atmosphérique – circuit défaillant
P2227|Capteur de pression atmosphérique – plage/performance
P2228|Capteur de pression atmosphérique – signal bas
P2229|Capteur de pression atmosphérique – signal haut
P222A|Capteur de pression atmosphérique – circuit intermittent
P2231|Sonde O2 banc 1 sonde 1 – signal court-circuité au chauffage
P2237|Sonde O2 banc 1 sonde 1 – circuit de courant de pompage ouvert
P2243|Sonde O2 banc 1 sonde 1 – tension de référence circuit ouvert
P2251|Sonde O2 banc 1 sonde 1 – circuit de masse virtuelle ouvert
P2257|Injection d'air secondaire – circuit de commande bas
P2258|Injection d'air secondaire – circuit de commande haut
P2261|Turbocompresseur – vanne de décharge (mécanique)
P2262|Pression de suralimentation non détectée (mécanique)
P2263|Turbocompresseur – performance du système de suralimentation
P2264|Capteur de présence d'eau dans le gazole – circuit défaillant
P2265|Capteur de présence d'eau dans le gazole – plage/performance
P2266|Capteur de présence d'eau dans le gazole – signal bas
P2267|Capteur de présence d'eau dans le gazole – signal haut
P2269|Présence d'eau dans le gazole
P2270|Sonde O2 banc 1 sonde 2 – signal bloqué pauvre
P2271|Sonde O2 banc 1 sonde 2 – signal bloqué riche
P2272|Sonde O2 banc 2 sonde 2 – signal bloqué pauvre
P2273|Sonde O2 banc 2 sonde 2 – signal bloqué riche
P2279|Fuite d'air à l'admission
P2299|Incohérence entre pédale d'accélérateur et pédale de frein
P2300|Bobine d'allumage A – circuit primaire bas
P2301|Bobine d'allumage A – circuit primaire haut
P2302|Bobine d'allumage A – circuit secondaire
P2303|Bobine d'allumage B – circuit primaire bas
P2304|Bobine d'allumage B – circuit primaire haut
P2305|Bobine d'allumage B – circuit secondaire
P2306|Bobine d'allumage C – circuit primaire bas
P2307|Bobine d'allumage C – circuit primaire haut
P2308|Bobine d'allumage C – circuit secondaire
P2309|Bobine d'allumage D – circuit primaire bas
P230A|Bobine d'allumage D – circuit primaire haut
P230B|Bobine d'allumage D – circuit secondaire
P230C|Bobine d'allumage E – circuit primaire bas
P230D|Bobine d'allumage E – circuit primaire haut
P230E|Bobine d'allumage E – circuit secondaire
P230F|Bobine d'allumage F – circuit primaire bas
P2310|Bobine d'allumage F – circuit primaire haut
P2311|Bobine d'allumage F – circuit secondaire
P2312|Bobine d'allumage G – circuit primaire bas
P2313|Bobine d'allumage G – circuit primaire haut
P2314|Bobine d'allumage G – circuit secondaire
P2315|Bobine d'allumage H – circuit primaire bas
P2316|Bobine d'allumage H – circuit primaire haut
P2317|Bobine d'allumage H – circuit secondaire
P2318|Bobine d'allumage I – circuit primaire bas
P2319|Bobine d'allumage I – circuit primaire haut
P231A|Bobine d'allumage I – circuit secondaire
P231B|Bobine d'allumage J – circuit primaire bas
P231C|Bobine d'allumage J – circuit primaire haut
P231D|Bobine d'allumage J – circuit secondaire
P231E|Bobine d'allumage K – circuit primaire bas
P231F|Bobine d'allumage K – circuit primaire haut
P2320|Bobine d'allumage K – circuit secondaire
P2321|Bobine d'allumage L – circuit primaire bas
P2322|Bobine d'allumage L – circuit primaire haut
P2323|Bobine d'allumage L – circuit secondaire
P2400|Pompe de détection de fuite EVAP – circuit de commande ouvert
P2401|Pompe de détection de fuite EVAP – circuit de commande bas
P2402|Pompe de détection de fuite EVAP – circuit de commande haut
P2404|Capteur de la pompe de détection de fuite EVAP – plage/performance
P2413|Performance du système EGR
P2414|Sonde O2 banc 1 sonde 1 – prise d'air à l'échappement
P2415|Sonde O2 banc 2 sonde 1 – prise d'air à l'échappement
P2425|Vanne de refroidissement EGR – circuit de commande ouvert
P2426|Vanne de refroidissement EGR – circuit de commande bas
P2427|Vanne de refroidissement EGR – circuit de commande haut
P2428|Température des gaz d'échappement trop élevée (banc 1)
P2429|Température des gaz d'échappement trop élevée (banc 2)
P2440|Vanne d'air secondaire bloquée ouverte (banc 1)
P2441|Vanne d'air secondaire bloquée fermée (banc 1)
P2452|Capteur de pression différentielle du filtre à particules – circuit défaillant
P2453|Capteur de pression différentielle du filtre à particules – plage/performance
P2454|Capteur de pression différentielle du filtre à particules – signal bas
P2455|Capteur de pression différentielle du filtre à particules – signal haut
P2456|Capteur de pression différentielle du filtre à particules – circuit intermittent
P2457|Performance du refroidisseur EGR
P2458|Durée de régénération du filtre à particules
P2459|Fréquence de régénération du filtre à particules
P2463|Accumulation de suie dans le filtre à particules
P2500|Borne lampe de l'alternateur – circuit bas
P2501|Borne lampe de l'alternateur – circuit haut
P2502|Tension de charge
P2503|Tension de charge basse
P2504|Tension de charge haute
P2509|Alimentation du calculateur – coupure intermittente
P2530|Contacteur d'allumage (position marche) – circuit
P2610|Calculateur – minuterie interne moteur arrêté – performance
P2635|Pompe à carburant A – débit faible / performance
U0001|Bus CAN haute vitesse – défaillance
U0002|Bus CAN haute vitesse – performance
U0003|Bus CAN haute vitesse (+) – circuit ouvert
U0004|Bus CAN haute vitesse (+) – circuit bas
U0005|Bus CAN haute vitesse (+) – circuit haut
U0006|Bus CAN haute vitesse (−) – circuit ouvert
U0007|Bus CAN haute vitesse (−) – circuit bas
U0008|Bus CAN haute vitesse (−) – circuit haut
U0009|Bus CAN haute vitesse (−) court-circuité au (+)
U0010|Bus CAN moyenne vitesse – défaillance
U0019|Bus CAN basse vitesse – défaillance
U0073|Bus de communication A – arrêt (bus off)
U0074|Bus de communication B – arrêt (bus off)
U0100|Perte de communication avec le calculateur moteur
U0101|Perte de communication avec le calculateur de boîte de vitesses
U0102|Perte de communication avec le module de boîte de transfert
U0103|Perte de communication avec le module de sélection de vitesses
U0104|Perte de communication avec le module de régulateur de vitesse
U0105|Perte de communication avec le module de commande des injecteurs
U0107|Perte de communication avec le module de commande du papillon
U0109|Perte de communication avec le module de pompe à carburant
U0121|Perte de communication avec le calculateur ABS
U0122|Perte de communication avec le module de contrôle de stabilité
U0126|Perte de communication avec le capteur d'angle volant
U0131|Perte de communication avec le module de direction assistée
U0140|Perte de communication avec le boîtier de servitude (UCH / BCM)
U0151|Perte de communication avec le calculateur d'airbag
U0155|Perte de communication avec le combiné d'instruments
U0164|Perte de communication avec le module de climatisation
U0167|Perte de communication avec le module antidémarrage
U0184|Perte de communication avec l'autoradio
U0300|Incompatibilité de version logicielle entre calculateurs
U0401|Données invalides reçues du calculateur moteur
U0402|Données invalides reçues du calculateur de boîte de vitesses
U0415|Données invalides reçues du calculateur ABS
U0422|Données invalides reçues du boîtier de servitude
U0423|Données invalides reçues du combiné d'instruments
"""
}
