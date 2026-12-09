CC = cc
CFLAGS = -Wall -Wextra -g -Isrc
# Sorun-5 fix: -Werror only on our own hand-written sources, so a new
# warning there fails the build (that was the whole point -- the 7
# pre-existing warnings this limit was meant to catch were all in our own
# code). Deliberately NOT applied to parser.tab.c/lexer.yy.c: those are
# flex/bison-generated, we don't control their warnings (e.g. the
# generated-but-unused `input`/`yyunput` helpers), and -Werror on
# generated code would make the build fragile to flex/bison version
# differences rather than to our own regressions.
OWN_CFLAGS = $(CFLAGS) -Werror
SRC = src

MUSL_CC ?= musl-gcc

# runtime-musl.o: -target musl icin (statik musl). musl-gcc yoksa atlanir.
MUSL_RUNTIME = $(if $(shell command -v $(MUSL_CC) 2>/dev/null),runtime-musl.o)

all: rapidc runtime.o $(MUSL_RUNTIME)

$(SRC)/lexer.yy.c: $(SRC)/lexer.l $(SRC)/parser.tab.h
	flex -o $(SRC)/lexer.yy.c $(SRC)/lexer.l

$(SRC)/parser.tab.c $(SRC)/parser.tab.h: $(SRC)/parser.y
	bison -d -o $(SRC)/parser.tab.c $(SRC)/parser.y

# Own sources compiled to objects with -Werror, then linked with the
# generated parser/lexer (built without -Werror, see OWN_CFLAGS comment).
main.o: $(SRC)/main.c $(SRC)/ast.h $(SRC)/semantic.h $(SRC)/codegen.h $(SRC)/module.h
	$(CC) $(OWN_CFLAGS) -c -o main.o $(SRC)/main.c

ast.o: $(SRC)/ast.c $(SRC)/ast.h
	$(CC) $(OWN_CFLAGS) -c -o ast.o $(SRC)/ast.c

semantic.o: $(SRC)/semantic.c $(SRC)/semantic.h
	$(CC) $(OWN_CFLAGS) -c -o semantic.o $(SRC)/semantic.c

codegen.o: $(SRC)/codegen.c $(SRC)/codegen.h
	$(CC) $(OWN_CFLAGS) -c -o codegen.o $(SRC)/codegen.c

var_struct_map.o: $(SRC)/var_struct_map.c $(SRC)/var_struct_map.h
	$(CC) $(OWN_CFLAGS) -c -o var_struct_map.o $(SRC)/var_struct_map.c

module.o: $(SRC)/module.c $(SRC)/module.h
	$(CC) $(OWN_CFLAGS) -c -o module.o $(SRC)/module.c

ffi_check.o: $(SRC)/ffi_check.c $(SRC)/ffi_check.h $(SRC)/ast.h
	$(CC) $(OWN_CFLAGS) -c -o ffi_check.o $(SRC)/ffi_check.c

parser.tab.o: $(SRC)/parser.tab.c
	$(CC) $(CFLAGS) -c -o parser.tab.o $(SRC)/parser.tab.c

lexer.yy.o: $(SRC)/lexer.yy.c
	$(CC) $(CFLAGS) -c -o lexer.yy.o $(SRC)/lexer.yy.c

rapidc: main.o ast.o semantic.o codegen.o var_struct_map.o module.o ffi_check.o parser.tab.o lexer.yy.o
	$(CC) $(CFLAGS) -o rapidc main.o ast.o semantic.o codegen.o var_struct_map.o module.o ffi_check.o parser.tab.o lexer.yy.o

# M5: runtime.c is compiled to a .o once and linked into every program rapidc produces.
# runtime.c now calls libm's pow/powf (for the ** operator's float case), so
# compiling it needs -lm too, same as any other libm consumer.
#
# Each function/datum goes into its own section (-ffunction-sections /
# -fdata-sections) so that rapidc's final link, which passes --gc-sections,
# can drop every rapidc_* helper the program never calls (and with them the
# libc/libm imports only those helpers needed, e.g. pow/powf).
runtime.o: $(SRC)/runtime.c
	$(CC) $(OWN_CFLAGS) -ffunction-sections -fdata-sections -c -o runtime.o $(SRC)/runtime.c -lm

# Musl modu testi: run_tests.sh her derlemeye -target musl ekler (musl-gcc gerekir).
test-musl: all
	RAPIDC_TARGET=musl bash run_tests.sh

runtime-musl.o: $(SRC)/runtime.c
	$(MUSL_CC) $(OWN_CFLAGS) -ffunction-sections -fdata-sections -c -o runtime-musl.o $(SRC)/runtime.c -lm

test: all
	./run_tests.sh

clean:
	rm -f rapidc *.o $(SRC)/lexer.yy.c $(SRC)/parser.tab.c $(SRC)/parser.tab.h

.PHONY: all clean test
