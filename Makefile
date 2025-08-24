CFLAGS += -std=c++17 -O0 -Wall -Wextra -Wpedantic -fobjc-arc -fobjc-weak -Wno-c99-extensions -Wno-unused-command-line-argument #MACOSX_DEPLOYMENT_TARGET=15.4
CFLAGS += -MMD -MP
LDFLAGS += -framework Metal -framework QuartzCore -framework Cocoa -framework Foundation

SRCS := $(wildcard *.cpp) $(wildcard *.cc) $(wildcard *.mm)
OBJS := $(patsubst %.cpp,%.o,$(filter %.cpp,$(SRCS))) \
		$(patsubst %.cc,%.o,$(filter %.cc,$(SRCS)))   \
		$(patsubst %.mm,%.o,$(filter %.mm,$(SRCS)))
MDFS := $(patsubst %.cpp,%.d,$(filter %.cpp,$(SRCS))) \
		$(patsubst %.cc,%.d,$(filter %.cc,$(SRCS)))   \
		$(patsubst %.mm,%.d,$(filter %.mm,$(SRCS)))

.PHONY: prune clean
.DEFAULT_GOAL := all

all: app
	@./app

$(OBJS): dep

app: $(OBJS)
	@c++ $(LDFLAGS) -o $@ $^

%.o: %.cpp
	@c++ $(CFLAGS) -c -o $@ $<

%.o: %.cc
	@c++ $(CFLAGS) -c -o $@ $<

%.o: %.mm
	@c++ $(CFLAGS) -c -o $@ $<

prune:
	@rm -f $(OBJS) $(MDFS)

clean: prune
	@rm -f app

-include $(MDFS)
include dep.mk

