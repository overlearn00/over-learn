import {
  Award,
  Bell,
  BookOpen,
  Check,
  ChevronDown,
  CircleHelp,
  Menu,
  X,
  CircleUser,
  Contrast,
  CreditCard,
  FileText,
  FlaskConical,
  Globe,
  GraduationCap,
  House,
  Image,
  Languages,
  LayoutTemplate,
  LayoutDashboard,
  ListChecks,
  Lock,
  LogOut,
  Plus,
  Scale,
  ScrollText,
  Search,
  Settings,
  Shapes,
  ShieldCheck,
  Smile,
  Tags,
  Trash2,
  TrendingUp,
  Upload,
  Users,
} from 'lucide-react';

/**
 * LES ICÔNES, PAR NOM.
 *
 * Pourquoi un registre fermé plutôt qu'un import libre dans chaque écran :
 *
 *  1. UNE ICÔNE PAR IDÉE. Si « matières » prend `Shapes` ici, elle le prend
 *     partout. Un import libre finirait par donner trois pictogrammes au même
 *     concept selon l'écran qui l'affiche — et l'élève, lui, apprend le
 *     pictogramme avant le mot.
 *  2. UNE SEULE LICENCE À SUIVRE. lucide-react est sous licence ISC ; ce
 *     fichier est le seul endroit qui en dépend, donc le seul à relire le jour
 *     où l'on change de jeu d'icônes.
 *
 * Ce que ce composant ne fait JAMAIS : porter le sens à lui seul. Le `<svg>`
 * est `aria-hidden`, parce qu'il accompagne toujours un libellé venu de
 * `ui_strings`. Une icône sans texte serait intraduisible, inaudible au
 * lecteur d'écran, et illisible pour qui ne connaît pas la convention.
 *
 * Aucune icône directionnelle (flèche, chevron latéral) dans ce registre : en
 * arabe, elle devrait se retourner, et une icône qui ne se retourne pas dit
 * l'inverse de ce qu'elle montre. Le seul chevron admis pointe vers le bas,
 * qui n'a pas de miroir.
 */
const ICONS = {
  // Navigation de l'élève
  home: House,
  exercises: ListChecks,
  courses: BookOpen,
  progress: TrendingUp,
  badges: Award,
  avatar: Smile,
  help: CircleHelp,

  // Espace parent
  dashboard: LayoutDashboard,
  children: Users,
  notifications: Bell,
  billing: CreditCard,
  settings: Settings,

  // Administration
  texts: FileText,
  lessons: BookOpen,
  themes: Tags,
  subjects: Shapes,
  // Les niveaux scolaires : la toque des remises de diplôme. Pas une échelle
  // ni un escalier — l'un et l'autre sont directionnels, et se retourneraient
  // mal en arabe.
  levels: GraduationCap,
  strings: Languages,
  legal: Scale,
  team: Users,
  journal: ScrollText,
  families: House,
  media: Image,
  import: Upload,
  security: ShieldCheck,
  simulation: FlaskConical,
  // Le site public : une page avec son bandeau et ses blocs.
  site: LayoutTemplate,

  // Compte et actions courantes
  account: CircleUser,
  signOut: LogOut,
  language: Globe,
  // Le thème : un disque mi-clair mi-sombre. Pas de soleil ni de lune —
  // l'un des deux voudrait dire « il fait jour », et le réglage a trois
  // positions, dont « automatique ».
  theme: Contrast,
  expand: ChevronDown,
  menu: Menu,
  close: X,
  add: Plus,
  remove: Trash2,
  search: Search,
  done: Check,
  locked: Lock,
} as const;

export type IconName = keyof typeof ICONS;

export function Icon({ name, large = false }: { name: IconName; large?: boolean }) {
  const Glyph = ICONS[name];
  return (
    <span aria-hidden="true" className={large ? 'ol-icon ol-icon--large' : 'ol-icon'}>
      {/* Pas de taille passée au composant : elle viendrait en pixels, et la
          charte veut un token. C'est le conteneur qui dimensionne le SVG. */}
      <Glyph absoluteStrokeWidth />
    </span>
  );
}
