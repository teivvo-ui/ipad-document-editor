#import "LibraryController.h"
#import "DocumentStore.h"
#import "EditorController.h"
#import "MWFormatPanel.h"

@interface MWLayoutPreview : UIView
@property (nonatomic) NSInteger style;
@end
@implementation MWLayoutPreview
- (void)drawRect:(CGRect)rect {
    [[UIColor colorWithWhite:.91 alpha:1] setFill];
    [[UIBezierPath bezierPathWithRoundedRect:CGRectInset(self.bounds,1,1) cornerRadius:5] fill];
    CGFloat w=self.bounds.size.width,h=self.bounds.size.height;
    [[UIColor colorWithWhite:.99 alpha:1] setFill];
    [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(5,4,w-10,8) cornerRadius:2] fill];
    CGRect page=CGRectMake(18,17,w-36,h-24);
    if (self.style==MWEditorLayoutSidebar) page.size.width-=20;
    if (self.style==MWEditorLayoutRibbon) { page.origin.y+=10;page.size.height-=10; }
    if (self.style==MWEditorLayoutBottomPanel) page.size.height-=14;
    [[UIColor whiteColor] setFill];
    [[UIBezierPath bezierPathWithRect:page] fill];
    [[UIColor colorWithWhite:.74 alpha:1] setFill];
    CGFloat textWidth=MAX(8,page.size.width-12);
    for (NSInteger i=0;i<4;i++) {
        CGFloat lineWidth=i==3?textWidth*.65:textWidth;
        [[UIBezierPath bezierPathWithRect:CGRectMake(page.origin.x+6,page.origin.y+7+i*7,lineWidth,2)] fill];
    }
    [[UIColor colorWithRed:.77 green:.86 blue:.98 alpha:1] setFill];
    if (self.style==MWEditorLayoutRibbon)
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(5,14,w-10,10) cornerRadius:2] fill];
    else if (self.style==MWEditorLayoutBottomPanel)
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(5,h-19,w-10,14) cornerRadius:3] fill];
    else
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(w-28,16,23,h-21) cornerRadius:3] fill];
}
@end

@interface MWLayoutSettingsController : UIViewController <UITableViewDataSource,UITableViewDelegate>
@property (nonatomic, strong) UITableView *table;
@end
@implementation MWLayoutSettingsController
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title=@"Apariencia del editor";
    self.view.backgroundColor=[UIColor colorWithWhite:.96 alpha:1];
    self.table=[[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStyleGrouped];
    self.table.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;
    self.table.dataSource=self;
    self.table.delegate=self;
    self.table.rowHeight=92;
    [self.view addSubview:self.table];
}
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section { return 3; }
- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    return @"ELEGÍ CÓMO MOSTRAR LAS HERRAMIENTAS";
}
- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    return @"El cambio se aplica al abrir un documento. No modifica los archivos, el guardado ni la exportación. El diseño predeterminado es Barra lateral.";
}
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell=[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    cell.selectionStyle=UITableViewCellSelectionStyleDefault;
    NSArray *names=@[@"Ribbon superior",@"Panel inferior expandible",@"Barra lateral derecha"];
    NSArray *details=@[@"Pestañas y controles arriba de la página.",
                       @"Herramientas que se despliegan desde abajo.",
                       @"Inspector de formato al lado del documento."];
    MWLayoutPreview *preview=[[MWLayoutPreview alloc] initWithFrame:CGRectMake(14,12,100,66)];
    preview.style=indexPath.row;
    [cell.contentView addSubview:preview];
    UILabel *name=[[UILabel alloc] initWithFrame:CGRectMake(130,15,cell.contentView.bounds.size.width-170,25)];
    name.autoresizingMask=UIViewAutoresizingFlexibleWidth;
    name.font=[UIFont boldSystemFontOfSize:16];
    name.text=names[indexPath.row];
    [cell.contentView addSubview:name];
    UILabel *detail=[[UILabel alloc] initWithFrame:CGRectMake(130,40,cell.contentView.bounds.size.width-170,36)];
    detail.autoresizingMask=UIViewAutoresizingFlexibleWidth;
    detail.numberOfLines=2;
    detail.font=[UIFont systemFontOfSize:12];
    detail.textColor=[UIColor grayColor];
    detail.text=details[indexPath.row];
    [cell.contentView addSubview:detail];
    NSInteger current=[[NSUserDefaults standardUserDefaults] integerForKey:MWEditorLayoutPreference];
    cell.accessoryType=current==indexPath.row?UITableViewCellAccessoryCheckmark:UITableViewCellAccessoryNone;
    return cell;
}
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.row<0 || indexPath.row>2) return;
    [[NSUserDefaults standardUserDefaults] setInteger:indexPath.row forKey:MWEditorLayoutPreference];
    [[NSUserDefaults standardUserDefaults] synchronize];
    [self.table reloadData];
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
}
@end

@interface LibraryController () <UITableViewDataSource,UITableViewDelegate,UISearchBarDelegate>
@property (nonatomic, strong) UITableView *table;
@property (nonatomic, strong) UITableView *sidebar;
@property (nonatomic, strong) UISearchBar *search;
@property (nonatomic, strong) UILabel *heading;
@property (nonatomic, copy) NSString *folder;
@property (nonatomic) NSInteger mode; // 0 all, 1 recent, 2 folder, 3 trash
@property (nonatomic, strong) NSArray *visibleDocuments;
@end
@implementation LibraryController
- (void)viewDidLoad {
    [super viewDidLoad]; self.view.backgroundColor=[UIColor colorWithWhite:.97 alpha:1];
    self.heading=[[UILabel alloc] init]; self.heading.font=[UIFont boldSystemFontOfSize:24]; [self.view addSubview:self.heading];
    self.search=[[UISearchBar alloc] init]; self.search.placeholder=@"Buscar documentos"; self.search.delegate=self; [self.view addSubview:self.search];
    self.table=[[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain]; self.table.dataSource=self; self.table.delegate=self; self.table.rowHeight=62; [self.view addSubview:self.table];
    self.sidebar=[[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain]; self.sidebar.dataSource=self; self.sidebar.delegate=self; self.sidebar.rowHeight=48; self.sidebar.backgroundColor=[UIColor colorWithWhite:.94 alpha:1]; [self.view addSubview:self.sidebar];
    UIButton *add=[UIButton buttonWithType:UIButtonTypeSystem]; add.frame=CGRectMake(0,0,85,44); [add setTitle:@"+ Nuevo" forState:UIControlStateNormal]; [add addTarget:self action:@selector(newDocument) forControlEvents:UIControlEventTouchUpInside];
    UIButton *folder=[UIButton buttonWithType:UIButtonTypeSystem]; folder.frame=CGRectMake(0,0,90,44); [folder setTitle:@"+ Carpeta" forState:UIControlStateNormal]; [folder addTarget:self action:@selector(newFolder) forControlEvents:UIControlEventTouchUpInside];
    UIButton *filter=[UIButton buttonWithType:UIButtonTypeSystem]; filter.frame=CGRectMake(0,0,75,44); [filter setTitle:@"Ver ▾" forState:UIControlStateNormal]; [filter addTarget:self action:@selector(showFilter:) forControlEvents:UIControlEventTouchUpInside];
    self.navigationItem.rightBarButtonItems=@[[[UIBarButtonItem alloc] initWithCustomView:add],[[UIBarButtonItem alloc] initWithCustomView:folder],[[UIBarButtonItem alloc] initWithCustomView:filter]];
    self.navigationItem.leftBarButtonItem=[[UIBarButtonItem alloc] initWithTitle:@"Configuración" style:UIBarButtonItemStylePlain target:self action:@selector(openSettings)];
    self.navigationController.navigationBarHidden=NO;
    [self reload];
}
- (void)viewWillAppear:(BOOL)animated { [super viewWillAppear:animated]; [self reload]; }
- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews]; CGFloat w=self.view.bounds.size.width,h=self.view.bounds.size.height;
    BOOL wide=w>700; CGFloat side=wide?185:0;
    self.sidebar.hidden=!wide; self.sidebar.frame=CGRectMake(0,0,side,h);
    self.heading.frame=CGRectMake(side+18,12,w-side-24,35);
    self.search.frame=CGRectMake(side+8,53,w-side-16,46);
    self.table.frame=CGRectMake(side,103,w-side,h-103);
}
- (NSString *)titleForMode { if (self.mode==1) return @"Recientes"; if (self.mode==2) return self.folder; if (self.mode==3) return @"Papelera"; return @"Todos los documentos"; }
- (void)reload {
    self.heading.text=[self titleForMode];
    NSArray *all=[[DocumentStore shared] documentsInFolder:self.mode==2?self.folder:nil search:self.search.text trash:self.mode==3];
    self.visibleDocuments=(self.mode==1 && all.count>10)?[all subarrayWithRange:NSMakeRange(0,10)]:all;
    [self.table reloadData]; [self.sidebar reloadData]; self.title=@"";
}
- (NSInteger)tableView:(UITableView *)table numberOfRowsInSection:(NSInteger)section {
    return table==self.sidebar ? 3+[DocumentStore shared].folders.count : self.visibleDocuments.count;
}
- (NSString *)sidebarTitle:(NSInteger)row {
    if (row==0) return @"Recientes"; if (row==1) return @"Todos"; if (row==2) return @"Papelera";
    return [DocumentStore shared].folders[row-3];
}
- (UITableViewCell *)tableView:(UITableView *)table cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (table==self.sidebar) {
        UITableViewCell *cell=[table dequeueReusableCellWithIdentifier:@"side"] ?: [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"side"];
        cell.textLabel.text=[self sidebarTitle:indexPath.row]; cell.textLabel.font=[UIFont systemFontOfSize:15];
        cell.backgroundColor=(self.mode==1&&indexPath.row==0)||(self.mode==0&&indexPath.row==1)||(self.mode==3&&indexPath.row==2)||(self.mode==2&&indexPath.row>=3&&[self.folder isEqualToString:[self sidebarTitle:indexPath.row]]) ? [UIColor whiteColor] : [UIColor clearColor]; return cell;
    }
    UITableViewCell *cell=[table dequeueReusableCellWithIdentifier:@"doc"] ?: [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"doc"];
    NSDictionary *d=self.visibleDocuments[indexPath.row]; cell.textLabel.text=d[@"title"];
    NSDateFormatter *f=[[NSDateFormatter alloc] init]; f.dateStyle=NSDateFormatterMediumStyle; f.timeStyle=NSDateFormatterShortStyle;
    NSString *folder=[d[@"folder"] length]?d[@"folder"]:@"Sin carpeta";
    cell.detailTextLabel.text=[NSString stringWithFormat:@"%@ · %@",folder,[f stringFromDate:d[@"modified"]]];
    cell.accessoryType=UITableViewCellAccessoryDetailButton; return cell;
}
- (void)tableView:(UITableView *)table didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [table deselectRowAtIndexPath:indexPath animated:YES];
    if (table==self.sidebar) {
        if (indexPath.row==0) self.mode=1; else if (indexPath.row==1) self.mode=0; else if (indexPath.row==2) self.mode=3;
        else { self.mode=2; self.folder=[self sidebarTitle:indexPath.row]; }
        [self reload]; return;
    }
    NSDictionary *d=self.visibleDocuments[indexPath.row];
    if (self.mode==3) { [self showActionsForDocument:d source:[table cellForRowAtIndexPath:indexPath]]; return; }
    [self.navigationController pushViewController:[[EditorController alloc] initWithDocumentID:d[@"id"]] animated:YES];
}
- (void)tableView:(UITableView *)table accessoryButtonTappedForRowWithIndexPath:(NSIndexPath *)indexPath {
    if (table==self.table) [self showActionsForDocument:self.visibleDocuments[indexPath.row] source:[table cellForRowAtIndexPath:indexPath]];
}
- (void)presentSheet:(UIAlertController *)sheet source:(UIView *)source {
    UIPopoverPresentationController *p=sheet.popoverPresentationController;
    if (p) { p.sourceView=source ?: self.view; p.sourceRect=source?source.bounds:CGRectMake(100,50,1,1); }
    [self presentViewController:sheet animated:YES completion:nil];
}
- (void)showFilter:(UIView *)source {
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Ver" message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    NSArray *names=@[@"Recientes",@"Todos",@"Papelera"];
    for (NSInteger i=0;i<(NSInteger)names.count;i++) [a addAction:[UIAlertAction actionWithTitle:names[i] style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){ self.mode=i==0?1:i==1?0:3; [self reload]; }]];
    for (NSString *folder in [DocumentStore shared].folders) [a addAction:[UIAlertAction actionWithTitle:folder style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){ self.mode=2; self.folder=folder; [self reload]; }]];
    [a addAction:[UIAlertAction actionWithTitle:@"Cancelar" style:UIAlertActionStyleCancel handler:nil]]; [self presentSheet:a source:source];
}
- (void)openSettings {
    [self.navigationController pushViewController:[[MWLayoutSettingsController alloc] init] animated:YES];
}
- (void)newDocument {
    NSDictionary *d=[[DocumentStore shared] createDocumentInFolder:self.mode==2?self.folder:nil];
    if (d) [self.navigationController pushViewController:[[EditorController alloc] initWithDocumentID:d[@"id"]] animated:YES];
    else [self showLibraryError:@"No se pudo crear el documento. Comprobá el espacio disponible."];
}
- (void)showLibraryError:(NSString *)message {
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Error" message:message preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Aceptar" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}
- (void)newFolder {
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Nueva carpeta" message:nil preferredStyle:UIAlertControllerStyleAlert];
    [a addTextFieldWithConfigurationHandler:^(UITextField *f){ f.placeholder=@"Nombre"; }];
    [a addAction:[UIAlertAction actionWithTitle:@"Crear" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){ NSString *folder=[[DocumentStore shared] createFolder:a.textFields.firstObject.text]; if (folder) {self.mode=2;self.folder=folder;[self reload];} else [self showLibraryError:@"El nombre de la carpeta está vacío o ya existe."]; }]];
    [a addAction:[UIAlertAction actionWithTitle:@"Cancelar" style:UIAlertActionStyleCancel handler:nil]]; [self presentViewController:a animated:YES completion:nil];
}
- (void)showActionsForDocument:(NSDictionary *)d source:(UIView *)source {
    NSString *identifier=d[@"id"];
    UIAlertController *a=[UIAlertController alertControllerWithTitle:d[@"title"] message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    if (self.mode==3) {
        [a addAction:[UIAlertAction actionWithTitle:@"Recuperar" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){ [[DocumentStore shared] restoreDocument:identifier]; [self reload]; }]];
        [a addAction:[UIAlertAction actionWithTitle:@"Eliminar definitivamente" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x){ [self confirmPermanentDelete:d]; }]];
    } else {
        [a addAction:[UIAlertAction actionWithTitle:@"Renombrar" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){ [self rename:d]; }]];
        [a addAction:[UIAlertAction actionWithTitle:@"Duplicar" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){ [[DocumentStore shared] duplicateDocument:identifier]; [self reload]; }]];
        [a addAction:[UIAlertAction actionWithTitle:@"Mover" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){ [self move:d source:source]; }]];
        [a addAction:[UIAlertAction actionWithTitle:@"Mover a Papelera" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x){ [[DocumentStore shared] trashDocument:identifier]; [self reload]; }]];
    }
    [a addAction:[UIAlertAction actionWithTitle:@"Cancelar" style:UIAlertActionStyleCancel handler:nil]]; [self presentSheet:a source:source];
}
- (void)confirmPermanentDelete:(NSDictionary *)document {
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Eliminar definitivamente" message:[NSString stringWithFormat:@"%@ no podrá recuperarse.",document[@"title"]] preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Cancelar" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"Eliminar" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x){ [[DocumentStore shared] deleteDocumentForever:document[@"id"]]; [self reload]; }]];
    [self presentViewController:a animated:YES completion:nil];
}
- (void)rename:(NSDictionary *)d {
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Renombrar" message:nil preferredStyle:UIAlertControllerStyleAlert];
    [a addTextFieldWithConfigurationHandler:^(UITextField *f){ f.text=d[@"title"]; }];
    [a addAction:[UIAlertAction actionWithTitle:@"Guardar" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){ [[DocumentStore shared] renameDocument:d[@"id"] title:a.textFields.firstObject.text]; [self reload]; }]];
    [a addAction:[UIAlertAction actionWithTitle:@"Cancelar" style:UIAlertActionStyleCancel handler:nil]]; [self presentViewController:a animated:YES completion:nil];
}
- (void)move:(NSDictionary *)d source:(UIView *)source {
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Mover a carpeta" message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    NSMutableArray *folders=[NSMutableArray arrayWithObject:@""]; [folders addObjectsFromArray:[DocumentStore shared].folders];
    for (NSString *folder in folders) [a addAction:[UIAlertAction actionWithTitle:folder.length?folder:@"Sin carpeta" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){ [[DocumentStore shared] moveDocument:d[@"id"] folder:folder]; [self reload]; }]];
    [a addAction:[UIAlertAction actionWithTitle:@"Cancelar" style:UIAlertActionStyleCancel handler:nil]]; [self presentSheet:a source:source];
}
- (void)searchBar:(UISearchBar *)searchBar textDidChange:(NSString *)searchText { [self reload]; }
- (NSArray *)keyCommands { return @[[UIKeyCommand keyCommandWithInput:@"n" modifierFlags:UIKeyModifierCommand action:@selector(newDocument)], [UIKeyCommand keyCommandWithInput:@"f" modifierFlags:UIKeyModifierCommand action:@selector(focusSearch)]]; }
- (void)focusSearch { [self.search becomeFirstResponder]; }
@end
