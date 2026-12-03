#version 330 compatibility
// DH generic objects on Iris are its flat clouds (and beacon beams). The pack
// draws its own volumetric clouds in the sky, so DH's are discarded; the
// beacon beams go with them (measured: Iris has no way to tell them apart).
void main() {
    discard;
}
