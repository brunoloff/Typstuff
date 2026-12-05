#include "document/unavailable_world.hpp"

namespace typstuff::document {

std::shared_ptr<CompiledDocument> UnavailableWorld::compile() {
    throw EngineError(why_.toStdString());
}

} // namespace typstuff::document
