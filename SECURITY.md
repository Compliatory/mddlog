# Politique de sécurité (proposée, #121)

Statut : proposition soumise à la revue du mainteneur. Elle décrit le canal de signalement ; elle
ne constitue ni un engagement de délai, ni un contrat de support, ni une certification.

## Signaler un défaut de sécurité

N'ouvrez pas d'issue publique pour un défaut exploitable. Utilisez le signalement privé de
vulnérabilité GitHub du dépôt :
<https://github.com/Compliatory/mddlog/security/advisories/new>.

Indiquez la version ou le commit, la plateforme et la chaîne de construction
(`mddlog-build-info.json` d'un paquet installé), une reproduction, et l'effet observé sur
l'admission, la durabilité, la lecture ou la vérification d'un journal. N'envoyez ni secret, ni
donnée de patient, ni journal réel non expurgé.

Aucun délai de réponse ou de correction n'est garanti à ce jour. Le responsable opérationnel et
les délais restent suivis par GAP-004 du [dossier de développement](software_development_file/README.md).

## Versions concernées

Voir la [politique de support](docs/support-policy.md).
