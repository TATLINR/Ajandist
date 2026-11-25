#pragma once

#include <QStringList>

#include "backend.h"

// Headless commands, so an agent can inspect the planner without a display.
int runCli(const QStringList &args, const Backend &backend);
