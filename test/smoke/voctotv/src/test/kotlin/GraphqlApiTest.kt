import com.apollographql.apollo.api.ApolloResponse
import com.apollographql.apollo.api.Operation
import de.justjanne.voctotv.voctoweb.graphql.LectureByGuidQuery
import de.justjanne.voctotv.voctoweb.graphql.LectureBySlugQuery
import de.justjanne.voctotv.voctoweb.graphql.LecturesByTagQuery
import kotlinx.coroutines.runBlocking
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

/** Runs the GraphQL queries that ship with VoctoTV. */
class GraphqlApiTest {
    private val graphql = Voctoweb.graphql

    @Test
    fun `shows a lecture by guid`() =
        runBlocking<Unit> {
            val data = graphql.query(LectureByGuidQuery(Voctoweb.lecture.guid)).execute().dataOrFail()

            assertEquals(Voctoweb.lecture.slug, data.lecture?.slug)
        }

    @Test
    fun `shows a lecture by slug`() =
        runBlocking<Unit> {
            val data = graphql.query(LectureBySlugQuery(Voctoweb.lecture.slug)).execute().dataOrFail()

            assertEquals(Voctoweb.lecture.guid, data.lectureBySlug?.guid)
        }

    @Test
    fun `lists lectures by tag`() =
        runBlocking<Unit> {
            val tag = Voctoweb.recentLectures.firstNotNullOf { it.tags.firstOrNull() }
            val data = graphql.query(LecturesByTagQuery(tag)).execute().dataOrFail()

            assertTrue(data.lectures.orEmpty().isNotEmpty(), "No lectures with tag $tag")
        }

    private fun <D : Operation.Data> ApolloResponse<D>.dataOrFail(): D {
        exception?.let { throw it }
        assertTrue(errors.isNullOrEmpty(), "GraphQL errors: $errors")
        return dataAssertNoErrors
    }
}
