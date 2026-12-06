public class GroupSelector {
  private int col;
  private String label;
  private float x, y, size;
  private boolean selected = false;

  public GroupSelector(int col, String label) {
    this.col = col;
    this.label = label;
    this.x = 10;
    this.y = 10;
    this.size = 10;
  }

  public void setDimensions(float x, float y, float size) {
    this.x = x;
    this.y = y;
    this.size = size;
  }

  // dimmed = another group is selected, so fade this one out
  public void drawThisSelector(boolean dimmed) {
    pushStyle();   // keeps our stroke / text settings from leaking into the segments and slider
    strokeWeight(selected ? 3 : 1);
    stroke(0, 0, 1, dimmed ? 70 : 255);
    fill(col, dimmed ? 70 : 255);
    square(x, y, size);

    textAlign(CENTER, CENTER);
    textSize(size * 0.45);
    if (dimmed) fill(0, 0, 1, 140);
    else fill(BG);
    text(label, x + size / 2, y + size / 2 - 1);
    popStyle();
  }

  public boolean isHovering(float px, float py) {
    return px > x && px < x + size && py > y && py < y + size;
  }

  public boolean isSelected() {
    return selected;
  }

  public void setSelected(boolean selected) {
    this.selected = selected;
  }
}
