 // Tree of features built purely from list order: each segment can sprout up to MAX_CHILDREN more.
// Angle = actual/estimated hours, length = actual hours, colour = group. Reshuffles itself every MAX_SHUFFLE_FRAMES frames.

final float ANGLE_RANGE = QUARTER_PI; // max lean away from straight up
final float SIBLING_SPREAD = 0.5; // radians between siblings so they don't overlap (0 = off)
final float LEN_SCALE = 18;   // px per hour: keeps the whole tree inside the 800px window in practically every shuffle
final int MAX_CHILDREN = 2; // most segments that can sprout from one segment
final int TRUNK_WEIGHT = 8;   // trunk thickness; each level up is 1px thinner (never below MIN_WEIGHT)
final int MIN_WEIGHT = 2;
final String DATA_FILE = "../feature_data_tree.csv";

// Colours: one per group, picked to be as far apart as possible (CIEDE2000) while all reading well on BG.
// They are ordered so that neighbouring groups (A, B, C...) are as different as possible.
final color BG = #11141B;
final color[] PALETTE = { #00DE72, #FD4EC3, #ABCF20, #AE9FFA, #E6BB63, #069DEE, #6DA451, #F96560, #00D9BF, #F36F1A };

final int MAX_SHUFFLE_FRAMES = 50; // frames between shuffles (60 frames = 1 second)
int shuffleFrame;

// One entry per CSV row (same index in every array, shuffled together)
int rowCount;
int[] ids;
String[] groups;
float[] ratios, hours;    // NaN when the feature has no actual hours yet

ArrayList<String> groupNames = new ArrayList<String>();
ArrayList<Branch> branches = new ArrayList<Branch>();
ArrayList<GroupSelector> selectors = new ArrayList<GroupSelector>();
String currentlySelected = "ALL", lastSelected = "ALL";   // must be non-null before the first buildTree()
float originX, originY;

Slider slider;

void setup() {
  pixelDensity(2);
  size(800, 800);
  colorMode(HSB, 360, 1, 1);   // Slider.pde draws its greys/whites in HSB
  strokeCap(ROUND);            // rounded joints so segments read as one continuous tree
  originX = width / 2;
  originY = height - 60;   // low origin so the tree grows upward into the window
  loadData();
  setSelectors(50, 10, 35);
  buildTree(true);
  
  slider = new Slider(20, height - 60, 10, 30, false);
}

void draw() {
  //Use lastSelected to detect a change in selectedGroup
  currentlySelected = getSelectedGroup();
  if (!currentlySelected.equals(lastSelected)) buildTree(false);
  lastSelected = currentlySelected;
  
  //println(currentlySelected);
  if (slider.getSlidePer() < 0.01) shuffleFrame = frameCount + 1; // dont shuffle
  else if (slider.getSlidePer() > 0.99) shuffleFrame = 1; // min (every frame)
  else{
    float per = slider.getSlidePer();
    shuffleFrame = round(MAX_SHUFFLE_FRAMES * (1 - per));
  }
  if (frameCount % shuffleFrame == 0) {
    shuffleData(); //Shuffle the data then rebuils the tree
    buildTree(false);
  }
  background(BG);
  strokeWeight(1);   // Slider never sets its own weight, so reset it or it inherits the last segment's
  slider.drawSlider();
  for (Branch b : branches) b.drawThisBranch();
  boolean filtering = !currentlySelected.equals("ALL");
  for (GroupSelector g : selectors) g.drawThisSelector(filtering && !g.isSelected());   // dim the others while filtering
  drawKey();
  for (Branch b : branches) b.drawLabels();   // labels last so nothing covers them
}

// re-read the csv
void keyPressed() {
  slider.moveWithKey();
  if (key == 'r' || key == 'R') {
    loadData();
    setSelectors(50, 10, 35);
    currentlySelected = "ALL";
    lastSelected = "ALL";
    buildTree(true);
  }
}

//on mouse pressed stuff
void mousePressed() {
  GroupSelector clicked = null;
  for (GroupSelector g : selectors) {
    if (g.isHovering(mouseX, mouseY)) clicked = g;
  }
  if (clicked == null) return;   // clicking the slider / tree must not change the filter

  boolean wasSelected = clicked.isSelected();
  for (GroupSelector g : selectors) g.setSelected(false);
  clicked.setSelected(!wasSelected);   // click again to go back to ALL
}

// shuffle applied to every data array together
void shuffleData() {
  for (int i = rowCount - 1; i > 0; i--) {
    swapRows(i, int(random(i + 1)));
  } 
}

void swapRows(int a, int b) {
  int tId = ids[a]; ids[a] = ids[b]; ids[b] = tId;
  String tGroup = groups[a]; groups[a] = groups[b]; groups[b] = tGroup;
  float tRatio = ratios[a];  ratios[a] = ratios[b]; ratios[b] = tRatio;
  float tHours = hours[a];   hours[a] = hours[b];   hours[b] = tHours;
}

// get data 
void loadData() {
  Table table = loadTable(sketchPath(DATA_FILE), "header");
  rowCount = table.getRowCount();
  ids = new int[rowCount];
  groups = new String[rowCount];
  ratios = new float[rowCount];
  hours = new float[rowCount];
  groupNames.clear();

  for (int i = 0; i < rowCount; i++) {
    TableRow row = table.getRow(i);
    ids[i] = row.getInt("id");
    groups[i] = row.getString("group");

    // Skip features with no usable estimate or actual
    float est = parseHours(row.getString("estimated_hours"));
    float act = parseHours(row.getString("actual_hours"));
    boolean done = !Float.isNaN(est) && !Float.isNaN(act) && est > 0 && act > 0;
    ratios[i] = done ? act / est : Float.NaN;
    hours[i] = done ? act : Float.NaN;

    if (!groupNames.contains(groups[i])) groupNames.add(groups[i]);
  }
}

// set group selector stuff
void setSelectors(float sx, float sy, float size){
  selectors.clear();
  for(String s : groupNames){
    GroupSelector newSelector = new GroupSelector(colorOf(s), labelOf(s));
    selectors.add(newSelector);
  }
  
  for(GroupSelector g : selectors){
    g.setDimensions(sx, sy, size);
    sx += size *1.2;
  }
}

// detect which groupName is currently selected
String getSelectedGroup(){
  GroupSelector selected = null;
  
  for (GroupSelector g : selectors){
    if (g.isSelected()) { 
      selected = g; 
      break;
    }
  }
  
  if (selected == null) return "ALL";
  int ind = selectors.indexOf(selected);
  return groupNames.get(ind);
}

// parse sheet cell to float
float parseHours(String cell) {
  if (cell == null) return Float.NaN;
  cell = cell.trim().replace(',', '.');
  if (cell.length() == 0) return Float.NaN;
  try {
    return Float.parseFloat(cell);
  }
  catch (NumberFormatException e) {
    return Float.NaN;
  }
}

//helper functions
float calculateAngle(float ratio) {
  float lean = constrain(-log(ratio) / log(2), -1, 1);   // over budget leans right
  return HALF_PI + lean * ANGLE_RANGE;
}

float calculateLength(float actualHours) {
  return actualHours * LEN_SCALE;
}

float[] endPointFinder(float sx, float sy, float len, float angle) {
  return new float[] { sx + len * cos(angle), sy - len * sin(angle) };
}

// Colour comes from the group's fixed position in groupNames, so shuffling never recolours
color colorOf(String group) {
  return PALETTE[groupNames.indexOf(group) % PALETTE.length];
}

// Short tag shown on the selector square: "Group A" -> "A"
String labelOf(String group) {
  String last = group.substring(group.lastIndexOf(' ') + 1);
  return last.length() > 2 ? last.substring(0, 1) : last;
}

// tree stuff
// parameter is used to prevent logging data on every build (shuffle) as log only needed once
void buildTree(boolean log) {
  branches.clear();

  // Only rows with hours are drawn, in their current order, in the selected group
  ArrayList<Integer> order = new ArrayList<Integer>();
  boolean showAll = currentlySelected.equals("ALL");
  for (int i = 0; i < rowCount; i++) {
    if (Float.isNaN(ratios[i])) continue;
    if (showAll || groups[i].equals(currentlySelected)) order.add(i);   // equals(), NOT ==
  }
  int n = order.size();

  float[][] endPoints = new float[n][];
  int[] depth = new int[n];
  Branch[] fan = new Branch[n];   // fan[p] holds the segments sprouting from segment p
  int deepest = 0;

  for (int k = 0; k < n; k++) {
    int r = order.get(k);
    float sx = originX, sy = originY;
    float spread = 0;
    Branch branch;

    if (k == 0) {
      // First segment is the trunk
      branch = new Branch();
      branches.add(branch);
    } else {
      int p = (k - 1) / MAX_CHILDREN;
      sx = endPoints[p][0];
      sy = endPoints[p][1];
      depth[k] = depth[p] + 1;

      // Siblings fan out evenly around the centre
      spread = ((k - 1) % MAX_CHILDREN - (MAX_CHILDREN - 1) / 2.0) * SIBLING_SPREAD;

      if (fan[p] == null) {
        fan[p] = new Branch();
        branches.add(fan[p]);
      }
      branch = fan[p];
    }

    float angle = calculateAngle(ratios[r]) + spread;
    float[] end = endPointFinder(sx, sy, calculateLength(hours[r]), angle);
    branch.createSegment(sx, sy, end[0], end[1], ids[r], colorOf(groups[r]), max(MIN_WEIGHT, TRUNK_WEIGHT - depth[k]));

    endPoints[k] = end;
    deepest = max(deepest, depth[k]);
  }

  if (log) println("Rows: " + rowCount + ", drawn: " + n + ", branches: " + branches.size() + ", levels: " + (n > 0 ? deepest + 1 : 0));
}

// Key in the bottom-right corner. Everything is drawn with the tree's own helpers
// (calculateAngle, calculateLength, colorOf), so it stays correct if you change ANGLE_RANGE or LEN_SCALE.
void drawKey() {
  final float W = 224, PAD = 12, MARGIN = 12, H = 166;
  final color PANEL = #181C26, EDGE = #2C3342, TEXT = #C9CED8, MUTED = #8A93A6;
  float x = width - W - MARGIN;
  float y = height - H - MARGIN;
  float tx = x + PAD;   // left edge of the content
  float ty = y + PAD;   // top of the content

  pushStyle();          // so our text/stroke settings don't leak into the labels or slider
  strokeWeight(1);
  stroke(EDGE);
  fill(PANEL);
  rect(x, y, W, H, 8);

  textAlign(LEFT, TOP);
  textSize(11);

  // 1. Angle: three short branches at the tilt that 0.5x, 1x and 2x would get
  fill(TEXT);
  text("Angle = actual / estimate", tx, ty);
  float[] shown = { 0.5, 1, 2 };
  String[] names = { "0.5x under", "1x on est.", "2x over" };
  float colW = (W - 2 * PAD) / shown.length;
  for (int i = 0; i < shown.length; i++) {
    float cx = tx + colW * (i + 0.5);
    float by = ty + 42;
    float[] tip = endPointFinder(cx, by, 26, calculateAngle(shown[i]));
    stroke(TEXT);
    strokeWeight(3);
    line(cx, by, tip[0], tip[1]);
    noStroke();
    fill(MUTED);
    textSize(10);
    textAlign(CENTER, TOP);
    text(names[i], cx, by + 6);
  }

  // 2. Length: a scale bar the same length a 5 hour segment is drawn
  textAlign(LEFT, TOP);
  textSize(11);
  fill(TEXT);
  text("Length = actual hours", tx, ty + 72);
  float barLen = calculateLength(5);
  float barY = ty + 98;
  stroke(TEXT);
  strokeWeight(2);
  line(tx, barY, tx + barLen, barY);
  line(tx, barY - 4, tx, barY + 4);
  line(tx + barLen, barY - 4, tx + barLen, barY + 4);
  noStroke();
  fill(MUTED);
  textSize(10);
  textAlign(LEFT, CENTER);
  text("5 hrs", tx + barLen + 8, barY - 1);

  // 3. Colour: one swatch per group, same letters as the selectors at the top
  textAlign(LEFT, TOP);
  textSize(11);
  fill(TEXT);
  text("Colour = group", tx, ty + 112);
  int n = groupNames.size();
  if (n > 0) {
    float gap = 3;
    float sw = min(16, (W - 2 * PAD - gap * (n - 1)) / n);
    textAlign(CENTER, CENTER);
    textSize(9);
    for (int i = 0; i < n; i++) {
      float sx = tx + i * (sw + gap);
      float sy = ty + 128;
      fill(colorOf(groupNames.get(i)));
      square(sx, sy, sw);
      fill(BG);
      text(labelOf(groupNames.get(i)), sx + sw / 2, sy + sw / 2 - 1);
    }
  }
  popStyle();
}
