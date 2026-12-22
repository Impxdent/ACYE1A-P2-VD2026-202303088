AS = aarch64-linux-gnu-as
LD = aarch64-linux-gnu-ld
QEMU = qemu-aarch64

SRCS = src/main.s src/bmp.s src/filtros.s src/esteganografia.s src/utils.s
OBJS = $(SRCS:.s=.o)
TARGET = editor_bmp

all: $(TARGET)

$(TARGET): $(OBJS)
	$(LD) -o $(TARGET) $(OBJS)

%.o: %.s
	$(AS) -g -o $@ $<

run: $(TARGET)
	$(QEMU) ./$(TARGET)

clean:
	rm -f $(OBJS) $(TARGET)