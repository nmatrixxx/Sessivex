# Sessivex EA 2.2

## Configurație

Fiecare grafic are cinci grupuri de setări, `ORDER 1` până la `ORDER 5`. Toate pornesc cu `Enabled=false`, lot fix 1,00, intrare la 22:58:57 în ora serverului, durată de 420 de secunde și `TakeProfitPoints=0`. Activează individual ordinele dorite. Fiecare grup are propriul `OrderX_VolumeMode`. Valoarea implicită este `FIXED_LOTS`, care folosește `OrderX_FixedLots`. `BALANCE_SCALED` folosește `OrderX_LotsPer1000Balance`, multiplicat cu balanța contului împărțită la 1.000 și rotunjit în jos la pasul brokerului.

Fiecare ordin calculează direcția la ora lui folosind reperul Sessivex selectat pe grafic. Dacă Bid este sub reper, rezultă BUY. Dacă Bid este peste reper, rezultă SELL. La egalitate se sare peste intrare. Există cel mult o încercare de trimitere pe ordin și zi de server. Durata se calculează de la prima execuție a poziției. Dacă dezactivezi un ordin, se opresc intrările viitoare ale acelui ordin și poziția deschisă rămâne sub gestionare.

Un TP pozitiv este exprimat în punctele MT5 ale simbolului. Este calculat de la Ask pentru BUY sau Bid pentru SELL și trimis brokerului cu ordinul. Prețul se aliniază la pasul simbolului, iar distanța față de prețul executat poate diferi din cauza alunecării la execuție. Zero dezactivează TP. Dacă TP-ul setat este incompatibil cu regulile simbolului, acel ordin este omis. Poziția se închide la TP sau prin cererea temporizată trimisă de robot. [Proprietățile simbolului în MQL5](https://www.mql5.com/en/docs/constants/environment_state/marketinfoconstants)

Pe un cont hedging, ordinele pot avea poziții simultane, fiecare cu durata și TP-ul său. Pe netting, robotul omite intrarea dacă există deja o poziție sau un ordin activ pe simbol. După un rezultat incert la trimiterea unei intrări pe netting, robotul suspendă celelalte intrări Sessivex 2.2 pe acel simbol până în următoarea zi a serverului. [Tipurile de cont în MQL5](https://www.mql5.com/en/docs/constants/environment_state/accountinformation)

## Grafic și panou

Pe graficele normale, Sessivex activează opțiunile native MT5 **Show Trade History** și **Show Trade Levels** la atașare și la reinițializarea provocată de schimbarea timeframe-ului. Barele, grila și celelalte opțiuni vizuale păstrează comportamentul din 2.1. Robotul elimină numai săgețile vechi Sessivex cu prefixul `REV20_`. `ShowPanel` controlează vizibilitatea panoului separat de marcajele native. Panoul rămâne oprit în backtest și optimizare. [Proprietățile graficului în MQL5](https://www.mql5.com/en/docs/constants/chartconstants/enum_chart_property)

Panoul calculează totalurile pentru toate cele cinci ordine ale aceleiași instanțe. `Order 1` păstrează MagicNumber-ul de bază. Ordinele 2–5 primesc identificatori interni derivați din acesta. Butoanele de închidere continuă să recunoască familia Sessivex din registru și istoricul intrării.

## Instalare și migrare

În MT5 IC Markets, selectează **Navigator → Expert Advisors → Sessivex_v2_2 → Sessivex_EA_v2_2**. Configurează ordinele dorite în **Inputs** înainte de a activa tranzacționarea.

Folosește fișierele din `SETS` pentru a prelua valorile unui preset 2.1. Copiile convertite transferă vechile setări de intrare, durată și volum în `Order 1`, păstrează setările comune și lasă toate ordinele dezactivate. Verifică modul de volum și lotul înainte de activare, deoarece un preset preia valorile salvate, inclusiv scalarea dacă era selectată.

La migrarea unei poziții din 2.1 cu același MagicNumber și simbol, `Order 1` o recunoaște și îi aplică durata configurată. Efectuează trecerea după ce pozițiile vechii instanțe au fost închise sau păstrează durata veche în `Order 1` până la închiderea acestora. Rulează o singură versiune cu aceeași identitate cont, server, simbol și magic.

Dacă imporți un preset 2.2 mai vechi exportat de tine, verifică modul din fiecare grup: formatul vechi salva doar `VolumeMode`. Preseturile livrate cu robotul au fost convertite.
