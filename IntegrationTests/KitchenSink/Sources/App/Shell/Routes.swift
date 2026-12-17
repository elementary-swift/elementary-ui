import ElementaryRouter

@Route
enum KitchenSinkRoute {
    @Path("/") case index
    @Path("/structure") case structure
    @Path("/state") case state
    @Path("/events") case events
    @Path("/focus") case focus
    @Path("/lifecycle") case lifecycle
    @Path("/effects") case effects
    @Path("/transitions") case transitions
    @Path("/animations") case animations
    @Path("/layout") case layout
}
