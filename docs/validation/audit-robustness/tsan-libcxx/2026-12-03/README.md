# Comparaison TSan du 3 décembre 2026 — #147

Exécution [47070899771](https://github.com/Compliatory/mddlog/actions/runs/47070899771) du
workflow `tsan-libcxx.yml`, tête de PR `713caec0c4b697b4a4789d9bce442aec500755d5`, sur un même
hôte GitHub (conteneur `gcc:16.1.0`, noyau Linux 7.0.0-1020-azure x86_64). Versions, commandes,
empreinte de `Repro.cpp`, bibliothèques chargées et statuts sont conservés ici ; empreintes dans
`SHA256SUMS`. Les journaux complets des exécutions sans rapport ne sont pas conservés (statut
dans `summary.txt`) ; pour la libc++ empaquetée, seul le premier rapport l'est.

| Variante | Exécutions avec rapport TSan (10 × 20 000 itérations) |
| --- | --- |
| libc++ 21.1.8 d'apt.llvm.org, non instrumentée | 6 / 10 |
| libc++/libc++abi/libunwind `llvmorg-21.1.8` construites avec `LLVM_USE_SANITIZER=Thread` | 0 / 10 |
| GCC 16.1.0 / libstdc++ (contrôle) | 0 / 10 |

Le rapport conservé oppose la destruction de `std::promise<void>` dans `libc++.so.1` à un
verrouillage de mutex antérieur du fil principal, comme l'observation initiale.

Le paquet d’exécution `libc++1` porte le commit `2078da43e25a`, celui du tag construit
(`environment.txt`) ; le script refuse désormais une exécution où ils diffèrent.

## Classement et décision

| Champ | Valeur |
| --- | --- |
| Dossier | signalement TSan Clang/libc++ promise/future (#147) |
| Auteur de la décision | Ambroise Leclerc |
| Date | 3 décembre 2026 |
| Révision évaluée | `713caec0c4b697b4a4789d9bce442aec500755d5` ; LLVM `llvmorg-21.1.8` (`2078da43e25a`) |
| Portée | ce reproducteur, Linux x86_64, Clang/libc++ 21.1.8 |
| Décision | **limitation d'instrumentation** |
| Matrice #121 | Clang/libc++ sous TSan revendiqué seulement avec une libc++ instrumentée ; le TSan qualifié reste GCC/libstdc++ |
| Candidate #122 | aucune revendication TSan sur le profil du consommateur ; pas de requalification de mddlog |

**Motif** : le signalement apparaît avec la libc++ non instrumentée et disparaît quand la même
version des sources est instrumentée, sans suppression.

**Réserves** : ce n'est pas une preuve d'absence de course. L'échantillon est fini, le reproducteur
est autonome, et les deux libc++ diffèrent aussi par leurs options de construction
(`RelWithDebInfo` locale contre paquet). Aucune référence amont n'a été recherchée. Les tests de
mddlog n'ont pas été rejoués avec la libc++ instrumentée ; #118 a retiré ce mécanisme
promise/future du logger.
